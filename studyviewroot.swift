//
//  studyviewroot.swift
//  wordroot
//
//  Created by Home on 9/18/25.
//

import SwiftUI

// MARK: - Design Tokens (협의 반영)
private enum DesignToken {
    // 컬럼 폭 (반응형 범위)
    static let wordColumnMin: CGFloat = 120
    static let wordColumnMax: CGFloat = 220
    static let wordColumnRatio: CGFloat = 0.35

    // 타이포그래피
    static let rootHeaderFont: Font = .title3.weight(.semibold)      // 1줄
    static let rootMeanFont: Font   = .callout                      // 2줄
    static let wordFont: Font       = .headline                      // 단어
    static let meaningFont: Font    = .subheadline                    // 첫 의미
    static let extraMeaningFont: Font = .subheadline                  // 추가 의미

    // 간격
    static let lineSpacing: CGFloat = 2
    static let rowSpacing: CGFloat  = 6
    static let sectionTop: CGFloat  = 8
    static let sectionBottom: CGFloat = 8
    static let rowExtraVerticalPadding: CGFloat = 10

    // 색상 (시스템 색을 우선 사용: 다크모드/가독성/색약 대응)
    static let secondaryText: Color = .secondary
    static let highlight: Color     = .accentColor   // 앱 전역 accentColor 사용
    static let rootMeanText: Color = .indigo
}

/// 루트별(같은 wordroot1만) 페이징하여 보여주는 화면
/// 파라미터: title, dataManager, entries
/// 규칙:
///  - 한 화면 = 같은 wordroot1 묶음만 표시
///  - 정렬: wordno 오름차순
///  - 행 포맷(줄 단위, 표/그리드 제거)
///    1줄: wordroot1 · matched_worddiv_f(아래 단어들의 값들을 순서대로, 중복 제거, "-" 구분)
///    2줄: mapped_rootmean (그룹에서 한 번만)
///    3줄~: • word  |  wordmean1  (고정폭 좌열로 단어 정렬)  /  다음 줄들에 wordmean2/3/4는 같은 세로선에서 시작
///  - 페이지 분할: 같은 wordroot1 묶음이 화면을 넘치면 "다음 페이지"로 이어서 표시
///  - 다음 루트 이동: 별도 버튼(선택)
struct StudyViewRoot: View {
    @EnvironmentObject var dataManager: WordDataManager
    @Environment(\.accessibilityDifferentiateWithoutColor) var noColor
    let title: String
    let entries: [RootEntry]
    let allowedCodes: Set<String>?

    @State private var selectedCode: String? = nil
    @State private var didInitCode = false

    init(title: String, entries: [RootEntry], allowedCodes: Set<String>? = nil) {
        self.title = title
        self.entries = entries
        self.allowedCodes = allowedCodes
        _selectedCode = State(initialValue: nil)
        _didInitCode = State(initialValue: false)
        _selectedRootIndex = State(initialValue: 0)
        _pageIndex = State(initialValue: 0)
    }

    // MARK: - 헬퍼 (내부)
    /// 현재 선택된 코드(있다면) 범위에서 해당 wordroot1의 모든 단어가 체크되었는지 여부
    private func isRootFullyChecked(_ root: String) -> Bool {
        // 코드/허용코드 필터 적용하여 이 root에 속하는 항목만 모으기
        let baseItems: [RootEntry]
        if let sel = selectedCode { // 선택 코드가 있으면 그 코드만
            baseItems = entries.filter { $0.wordroot1 == root && $0.codeTwoDigit == sel }
        } else if let codes = allowedCodes, !codes.isEmpty { // 허용 코드 세트가 있으면 그 세트만
            baseItems = entries.filter { entry in
                guard entry.wordroot1 == root, let c = entry.codeTwoDigit else { return false }
                return codes.contains(c)
            }
        } else { // 필터 없음
            baseItems = entries.filter { $0.wordroot1 == root }
        }

        guard !baseItems.isEmpty else { return false }
        // 해당 루트의 모든 항목이 체크되었는지 확인
        return baseItems.allSatisfy { checkedWordIDs.contains($0.idForView) }
    }

    // 화면 당 표시할 항목 수 (넘치면 "다음 페이지")
    private let itemsPerPage: Int = 12

    @State private var selectedRootIndex: Int = 0
    @State private var pageIndex: Int = 0
    @State private var checkedWordIDs: Set<String> = []
    @State private var containerWidth: CGFloat = 0
    private var columnWidth: CGFloat {
        min(max(containerWidth * DesignToken.wordColumnRatio,
                DesignToken.wordColumnMin),
            DesignToken.wordColumnMax)
    }

    // 루트별 그룹핑 + 정렬 (코드 필터 우선 적용)
    private var groupedByRoot: [(root: String, items: [RootEntry])] {
        let base: [RootEntry]
        if let sel = selectedCode { // 선택된 코드가 있으면 해당 코드만
            base = entries.filter { $0.codeTwoDigit == sel }
        } else if let codes = allowedCodes, !codes.isEmpty { // 선택 코드 없고 허용 코드 세트가 있으면 그 세트만
            base = entries.filter { entry in
                guard let c = entry.codeTwoDigit else { return false }
                return codes.contains(c)
            }
        } else { // 필터 없음
            base = entries
        }

        let grouped = Dictionary(grouping: base, by: { $0.wordroot1 })
        // 각 루트 내에서 wordno 오름차순 정렬
        let sortedTuples: [(String, [RootEntry])] = grouped.map { key, value in
            let sortedItems = value.sorted { ($0.wordno) < ($1.wordno) }
            return (key, sortedItems)
        }
        // 루트의 정렬 기준: 각 루트의 최소 wordno, 없으면 키값
        return sortedTuples.sorted { lhs, rhs in
            let lmin = lhs.1.first?.wordno ?? Int.max
            let rmin = rhs.1.first?.wordno ?? Int.max
            if lmin == rmin { return lhs.0 < rhs.0 }
            return lmin < rmin
        }
    }

    private var rootTitles: [String] { groupedByRoot.map { $0.root } }

    /// 주어진 코드(두 자리)에 해당하는 mapped_rootpart 전체 라벨을 반환 (예: "01 이동 단계")
    private func codeLabel(_ code: String) -> String? {
        guard code.count == 2 else { return nil }
        // entries 전역에서 해당 코드가 붙은 항목의 첫 라벨 사용
        if let e = entries.first(where: { $0.codeTwoDigit == code }) {
            return e.mapped_rootpart
        }
        return nil
    }
    
    /// allowedCodes가 있으면 정렬된 코드 배열(오름차순 두 자리 문자열)
    private var orderedCodes: [String] {
        guard let codes = allowedCodes, !codes.isEmpty else { return [] }
        return codes.sorted()
    }
    
    /// 현재 선택된 코드의 인덱스
    private var selectedCodeIndex: Int? {
        guard let sel = selectedCode else { return nil }
        return orderedCodes.firstIndex(of: sel)
    }

    /// 현재 표시할 코드 라벨 (우선 selectedCode, 없으면 현재 루트 첫 항목에서 추론)
    private var currentCodeLabel: String? {
        if let sel = selectedCode, let lbl = codeLabel(sel) { return lbl }
        // fallback: 현재 화면 루트의 첫 아이템에서 코드 라벨 추론
        if groupedByRoot.indices.contains(selectedRootIndex) {
            if let code = groupedByRoot[selectedRootIndex].items.first?.codeTwoDigit,
               let lbl = codeLabel(code) { return lbl }
        }
        return nil
    }

    /// 다음 파트 코드 (있으면 반환)
    private var nextCode: String? {
        guard let idx = selectedCodeIndex, idx < orderedCodes.count - 1 else { return nil }
        return orderedCodes[idx + 1]
    }

    var body: some View {
        VStack(spacing: 0) {
            // 그룹(코드) 네비게이션 바: allowedCodes가 주어지면 코드별 전환 버튼 노출
            if !orderedCodes.isEmpty {
                HStack(alignment: .center, spacing: 12) {
                    Spacer(minLength: 0)
                    HStack(spacing: 4) {
                        Button("<") {
                            guard let idx = selectedCodeIndex, idx > 0 else { return }
                            selectedCode = orderedCodes[idx - 1]
                            selectedRootIndex = 0
                            pageIndex = 0
                        }
                        .foregroundStyle(.primary)
                        .disabled(selectedCodeIndex == nil || selectedCodeIndex == 0)

                        if let sel = selectedCode, let label = codeLabel(sel) {
                            Text(label)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                        }

                        Button(">") {
                            guard let idx = selectedCodeIndex, idx < orderedCodes.count - 1 else { return }
                            selectedCode = orderedCodes[idx + 1]
                            selectedRootIndex = 0
                            pageIndex = 0
                        }
                        .foregroundStyle(.primary)
                        .disabled(selectedCodeIndex == nil || selectedCodeIndex == orderedCodes.count - 1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal)
                .padding(.vertical, 6)
            }

            // 코드 라벨 (allowedCodes가 없어서 상단 네비가 숨겨져도 라벨은 노출)
            if let lbl = currentCodeLabel, orderedCodes.isEmpty {
                Text(lbl)
                    .font(DesignToken.rootHeaderFont)
                    .foregroundStyle(.primary)
                    .lineSpacing(DesignToken.lineSpacing)
                    .padding(.horizontal)
                    .padding(.top, 8)
            }

            // 루트 선택 바 (별도 버튼)
            if !rootTitles.isEmpty {
                ZStack(alignment: .trailing) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(rootTitles.indices, id: \.self) { idx in
                                let r = rootTitles[idx]
                                Button(action: {
                                    selectedRootIndex = idx
                                    pageIndex = 0
                                }) {
                                    HStack(spacing: 6) {
                                        if isRootFullyChecked(r) {
                                            Image(systemName: "checkmark.square.fill")
                                                .font(.caption)
                                        }
                                        Text(r)
                                            .font(.headline)
                                    }
                                    .padding(.vertical, 6)
                                    .padding(.horizontal, 12)
                                    .background(selectedRootIndex == idx ? Color.secondary.opacity(0.2) : Color.clear)
                                    .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                    }

                    // 스와이프 힌트 (오른쪽 가장자리에 배치, 터치 방해 없음)
                    if rootTitles.count > 4 {
                        HStack {
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.trailing, 8)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                    }
                }
            }

            Divider()

            if groupedByRoot.indices.contains(selectedRootIndex) {
                let current = groupedByRoot[selectedRootIndex]
                // 코드 필터(StudyMain의 그룹 코드에 맞춰 필터링). allowedCodes가 없으면 필터링 안 함
                let codeSet: Set<String>? = {
                    if let sel = selectedCode { return Set([sel]) }
                    return nil
                }()
                let filtered = current.items.filter { entry in
                    guard let codeSet else { return true }
                    guard let code = entry.codeTwoDigit else { return false }
                    return codeSet.contains(code)
                }

                let total = filtered.count
                let pageCount = max(1, Int(ceil(Double(total) / Double(itemsPerPage))))
                let start = pageIndex * itemsPerPage
                let end = min(start + itemsPerPage, total)
                let pageSlice = (start < end) ? Array(filtered[start..<end]) : []

                // 본문 리스트 (같은 wordroot1만 표시)
                List {
                    Section {
                        if let first = pageSlice.first {
                            // 1줄: 루트 + 매칭 어근 목록(중복 제거, "-" 구분)
                            let ordered: [String] = pageSlice.reduce(into: []) { acc, e in
                                let v = e.matched_worddiv_f_str.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !v.isEmpty && !acc.contains(v) { acc.append(v) }
                            }
                            let joinedDivs = ordered.joined(separator: "-")
                            let rootIDsAll = filtered.map { $0.idForView }
                            let allChecked = !rootIDsAll.isEmpty && rootIDsAll.allSatisfy { checkedWordIDs.contains($0) }
                            let rootTitleDisplay = (allChecked ? "✓ " : "") + "\(first.wordroot1) · \(joinedDivs)"
                            Text(rootTitleDisplay)
                                .font(.headline)
                                .lineSpacing(DesignToken.lineSpacing)
                                .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 2, trailing: 12))
                            // 2줄: mapped_rootmean (한 번만, 아이콘과 함께)
                            HStack(alignment: .center, spacing: 6) {
                                Image(systemName: "arrowtriangle.right.fill")
                                    .symbolRenderingMode(.monochrome)
                                    .font(DesignToken.rootMeanFont)
                                    .foregroundStyle(DesignToken.rootMeanText)
                                Text(first.mapped_rootmean_str)
                                    .font(DesignToken.rootMeanFont)
                                    .bold()
                                    .foregroundStyle(DesignToken.rootMeanText)
                            }
                            .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 8, trailing: 12))
                        }
                        ForEach(pageSlice, id: \.idForView) { entry in
                            VStack(alignment: .leading, spacing: DesignToken.rowSpacing) {
                                HStack(alignment: .top, spacing: 10) {
                                    // Left column: checkbox + word (fixed width)
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        let isChecked = checkedWordIDs.contains(entry.idForView)
                                        Image(systemName: isChecked ? "checkmark.square" : "square")
                                            .font(.caption)
                                        highlightWord(entry.word, match: entry.matched_worddiv_f_str, underline: noColor)
                                            .font(DesignToken.wordFont)
                                    }
                                    .frame(width: columnWidth, alignment: .leading)

                                    // Right column: meaning
                                    Text(entry.wordMean1 ?? "")
                                        .font(DesignToken.meaningFont)
                                        .lineSpacing(DesignToken.lineSpacing)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .layoutPriority(1)
                                }
                                if let m2 = optionalTrim(entry.wordMean2), !m2.isEmpty {
                                    HStack(alignment: .top, spacing: 10) {
                                        Spacer().frame(width: columnWidth)
                                        Text(m2)
                                            .font(DesignToken.extraMeaningFont)
                                            .lineSpacing(DesignToken.lineSpacing)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .layoutPriority(1)
                                    }
                                }
                                if let m3 = optionalTrim(entry.wordMean3), !m3.isEmpty {
                                    HStack(alignment: .top, spacing: 10) {
                                        Spacer().frame(width: columnWidth)
                                        Text(m3)
                                            .font(DesignToken.extraMeaningFont)
                                            .lineSpacing(DesignToken.lineSpacing)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .layoutPriority(1)
                                    }
                                }
                                if let m4 = optionalTrim(entry.wordMean4), !m4.isEmpty {
                                    HStack(alignment: .top, spacing: 10) {
                                        Spacer().frame(width: columnWidth)
                                        Text(m4)
                                            .font(DesignToken.extraMeaningFont)
                                            .lineSpacing(DesignToken.lineSpacing)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .layoutPriority(1)
                                    }
                                }
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, DesignToken.rowExtraVerticalPadding)
                            .onTapGesture {
                                let isChecked = checkedWordIDs.contains(entry.idForView)
                                if isChecked { checkedWordIDs.remove(entry.idForView) }
                                else { checkedWordIDs.insert(entry.idForView) }
                            }
                            .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 8, trailing: 12))
                        }
                    }
                }
                .listStyle(.plain)
                .listRowSeparator(.hidden)
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { containerWidth = proxy.size.width }
                            .onChange(of: proxy.size.width) { oldWidth, newWidth in
                                containerWidth = newWidth
                            }
                    }
                )
                .safeAreaInset(edge: .bottom) {
                    HStack {
                        Spacer()
                        if pageIndex < pageCount - 1 {
                            Button("다음 페이지") {
                                withAnimation { pageIndex += 1 }
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, 14)
                        }
                    }
                    .padding(.horizontal)
                    .background(.ultraThinMaterial)
                }
            } else {
                // 빈 상태
                VStack(spacing: 12) {
                    Text("표시할 항목이 없습니다.")
                        .foregroundColor(.secondary)
                    Text("entries가 비어있거나 필드 매핑을 확인하세요.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .padding()
            }
        }
        .onAppear {
            if !didInitCode {
                if let first = orderedCodes.first {
                    selectedCode = first
                } else {
                    selectedCode = nil
                }
                didInitCode = true
            }
        }
        .navigationTitle(title)
    }
}

// MARK: - mapped_rootpart helpers (reverted)
// fallback 허용: 데이터가 섞여 있어도 최소한 보여주기 위함
private func rootPartValue(_ entry: RootEntry) -> String {
    // 우선순위: mapped_rootpart → (가능하면) rootpart
    if let primaryTrimmed = entry.mapped_rootpart?
        .trimmingCharacters(in: .whitespacesAndNewlines),
       !primaryTrimmed.isEmpty {
        return primaryTrimmed.precomposedStringWithCanonicalMapping
    }
#if compiler(>=5.9)
    // 만약 RootEntry에 rootpart가 존재한다면(옵셔널), 보조로 사용
    if let mirrorValue = Mirror(reflecting: entry).children.first(where: { $0.label == "rootpart" })?.value as? String {
        let t = mirrorValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return t.precomposedStringWithCanonicalMapping }
    }
#endif
    return ""
}
/// NFC + 트림 (대소문자 보존)
private func normalizedRootPart(_ entry: RootEntry) -> String {
    let raw = rootPartValue(entry)
    let noZW = raw.replacingOccurrences(of: "\u{200B}", with: "")
    return noZW.trimmingCharacters(in: .whitespacesAndNewlines)
}
/// 그룹 키는 단순 정규화 문자열
private func mappedRootPartKey(_ entry: RootEntry) -> String {
    return normalizedRootPart(entry)
}

/// 단어 안에서 matched root 부분만 색상/스타일로 하이라이트
private func highlightWord(_ word: String, match: String, underline: Bool = false) -> Text {
    let needle = match.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !needle.isEmpty else { return Text(word) }

    var result: Text? = nil
    var searchStart = word.startIndex

    while let range = word.range(of: needle, options: [.caseInsensitive], range: searchStart..<word.endIndex, locale: nil) {
        // 앞부분(하이라이트 전) 추가
        if range.lowerBound > searchStart {
            let before = String(word[searchStart..<range.lowerBound])
            result = (result ?? Text("")) + Text(before)
        }
        // 하이라이트 부분 추가
        let hit = String(word[range])
        let highlighted = Text(hit).foregroundStyle(DesignToken.highlight).fontWeight(.semibold).underline(underline)
        result = (result ?? Text("")) + highlighted
        // 다음 검색 위치로 이동
        searchStart = range.upperBound
    }

    // 남은 꼬리 부분 추가
    if searchStart < word.endIndex {
        let tail = String(word[searchStart..<word.endIndex])
        result = (result ?? Text("")) + Text(tail)
    }

    return result ?? Text(word)
}

private func optionalTrim(_ s: String?) -> String? {
    guard let s = s else { return nil }
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? nil : t
}

// RootEntry가 Identifiable이 아닐 수 있으므로, 안전한 id 생성 헬퍼
private extension RootEntry {
    var idForView: String {
        // wordno가 유니크라고 가정하고, 혹시 몰라 복합 키 구성
        let root = self.wordroot1
        let n = String(self.wordno)
        let w = self.word
        return "\(root)::\(n)::\(w)"
    }
}
