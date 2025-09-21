


import Foundation
import SwiftUI
import UIKit // Haptics & accessibility (UIImpactFeedbackGenerator / UIAccessibility)
import QuartzCore // For CATransaction.flush() to force immediate paint


/// 학습 화면(핵심구문 선택형)
/// - 주요 구성:
///   1) 상단 고정 헤더(어근 매칭/의미)
///   2) 메인 단어 배너(단어 조각 + "to+... → worddivNm" + 현재 의미)
///   3) 핵심 구문 선택 섹션(영/한 예문에서 텍스트 드래그 선택)
///   4) 의미/단어 네비게이션 버튼
///
/// - UI 가이드(전체 공통):
///   • 좌우 여백: 주요 섹션은 기본적으로 `.padding(.horizontal, 12)`
///   • 상하 여백: 섹션 내부는 12~20, 섹션 간 간격은 16
///   • 폰트 크기: 제목 `headline`, 부제/보조 `caption`/`caption2`, 메인 단어는 48pt 굵게
///   • 색상: 핵심 포인트는 .blue / 보조 텍스트는 .secondary, 안내 강조는 .teal
struct StudyViewPoint: View {
    @State private var currentMeaningIndex: Int = 1    // [보강] wordFragment(entry:) 뷰 헬퍼 (임시 구현)
    // 실험용 애니메이션 표시 여부(StudyMain의 "기본!!!"에서 토글 예정)
    @State private var showExperimentalAnimation: Bool = false
    // Step C(최종 요약 청록)에서 상단 예시 줄을 숨기기 위함
    @State private var hideHeaderExample: Bool = false
    private func mainWordBanner(entry: RootEntry, currentMeaningIndex: Int) -> some View {
        // showExperimentalAnimation 값은 상단 헤더의 "기본!!!" 버튼으로 토글됩니다.
        MainWordBannerView(
            animationsEnabled: (mode != .basic),   // ✅ 애니메이션 OFF (기본형)
            entry: entry,
            currentMeaningIndex: currentMeaningIndex,
            showExperimental: $showExperimentalAnimation,
            hideHeaderExample: $hideHeaderExample
        )
    }
    
    @ViewBuilder
    private func wordFragment(entry: RootEntry) -> some View {
        // TODO: entry의 단어 조각을 표시하도록 구현
        EmptyView()
    }


    // [보강] wordFragment(_:) 문자열 버전 (임시 구현)
    @ViewBuilder
    private func wordFragment(_ fragment: String) -> some View {
        Text(fragment)
    }

    let title: String
    @ObservedObject var dataManager: WordDataManager
    let entries: [RootEntry]
    // 화면 모드(기본: 핵심 구문 선택형)
    let mode: StudyMode

    init(title: String, dataManager: WordDataManager, entries: [RootEntry], mode: StudyMode = StudyMode.basic) {
        self.title = title
        self._dataManager = ObservedObject(wrappedValue: dataManager)
        self.entries = entries
        self.mode = mode
    }
    
    // 현재 학습 중인 단어/의미 인덱스 상태
    @State private var currentWordIndex: Int = 0
    @State private var allowSelectionInBasic: Bool = false
    
    // 사용자가 드래그로 선택한 핵심 구문(영/한)
    @State private var selectedKeyPhrase: (eng: String, kor: String)? = nil
    
    // 선택 완료 전에는 의미/단어 이동을 막아 학습 흐름을 고정
    @State private var showingSelection: Bool = true
    
    // 간단한 연출(등장 시 단계적 애니메이션)용
    @State private var animationStep: Int = 0
    // 즉시 활성화 보장용 토큰 (워치독)
    @State private var activationToken: Int = 0
    // 학습 완료 캐시(즉시 반응/재정렬 가속을 위해 메모리에 보관)
    @State private var completedWordnosCache: Set<Int> = []
    @State private var completedWordsCache: Set<String> = []

    // 정렬 결과 캐시(매 렌더마다 정렬 비용을 줄이기 위함)
    @State private var sortedCache: [RootEntry] = []
    // MARK: - ⬇︎ UI 조정 섹션 (한 곳에서 사이즈/여백 변경)
    private struct Layout {
        struct Timing {
            static let selectionHighlightDelay: TimeInterval = 0.0
            static let selectionPersistDelay: TimeInterval = 0.05
            static let activationDeadline: TimeInterval = 0.15
        }
        struct Insets { static let screenH: CGFloat = 12 }
        struct Header { static let height: CGFloat = 100 }
        struct Banner { static let height: CGFloat = 160 }
        /// 회색 박스(학습 섹션) 고정 규격
        struct Card {
            static let inner: CGFloat = 12   // 내부 상하좌우 패딩
            static let outerH: CGFloat = 8   // 바깥 좌우 여백
            // 기본 선택 UI(제목 1줄 + [영] 선택라인/박스 + [한] 선택라인/박스 + 간격들)를 모두 포함하는 최소 높이
            // 계산 근거(대략): 1줄(22) + 라인(20*2) + 박스(120*2) + 간격(16+12+6+6) ≈ 302 → 여유 포함 320
            static let fixedMinHeight: CGFloat = 320
        }
        struct Meaning { static let selectionLineH: CGFloat = 20 }
        struct KeyPhrase { static let selectionBoxH: CGFloat = 120 }
        struct Buttons { static let height: CGFloat = 30; static let corner: CGFloat = 3; static let rowHeight: CGFloat = 36; static let sectionMinHeight: CGFloat = 56 }
    }


    var body: some View {
        VStack(spacing: 0) {
            if let entry = currentEntry {
                // MARK: 상단 고정 헤더(어근 표시 바)
                // • 배경: systemBackground로 상단에 붙었을 때도 어색하지 않게
                // • 폰트: subheadline / semibold, 포인트 컬러는 .blue
                // • 상하 여백: 8
                stickyHeader(entry: entry)

                VStack(spacing: 16) { // 섹션 간 간격: 16
                    // MARK: 메인 단어 배너
                    mainWordBanner(entry: entry,currentMeaningIndex:currentMeaningIndex)
                        .frame(height: Layout.Banner.height, alignment: .top)

                    // MARK: 현재 의미 학습 섹션 (회색 박스 - 고정 위치)
                    if let currentMeaning = getCurrentMeaning(entry: entry) {
                        if mode != StudyMode.basic {
                            learningSection(entry: entry, meaning: currentMeaning)
                        } else {
                            // 보기 전용(선택값 우선, 없으면 wordexamN_s / wordkexamN_s)
                            basicCorePhrasesView(entry: entry, meaning: currentMeaning)
                        }
                    }

                    Spacer() // 네비 버튼을 화면 하단으로 밀어 고정

                    // MARK: 네비게이션 버튼 (고정 위치)
                    // • 버튼 높이: padding(10)로 터치 타깃 확보
                    // • 진행 중(선택 미완료)이면 비활성(.gray 배경 / .secondary 텍스트)
                    navigationButtons(entry: entry)
                }
                .padding(.horizontal, Layout.Insets.screenH) // 화면 모든 섹션 공통 좌우 여백
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                // 단어가 없을 때의 플레이스홀더
                Text("학습할 단어가 없습니다.")
                    .font(.title2)
                    .foregroundStyle(.secondary) // 보조 텍스트 색
                    .padding(.vertical, 24)
            }
        }
        .navigationTitle("")                   // 제목 숨김 (뒤로가기는 유지)
        .navigationBarTitleDisplayMode(.inline)
        .tint(.gray)                  // "< 학습 선택" 색상을 회색으로
        .onAppear {
            completedWordnosCache = loadCompletedWordnos()
            completedWordsCache = loadCompletedWords()
            recomputeSorted()
            resetToFirstMeaning()
            refreshActivationStateForCurrent()
        }
    }
    
  
    // '학습됨' 판정: 영/한 중심구문을 선택하고 '다음 단어/학습 완료'로 확정(저장)된 단어만 true
    private func wasStudied(_ entry: RootEntry) -> Bool {
        let wn = wordnoValue(entry)
        if wn != Int.max {
            return completedWordnosCache.contains(wn)
        } else {
            return completedWordsCache.contains(entry.word)
        }
    }


    // mapped_rootpart별 그룹 → 각 그룹 내 wordno 오름차순 → 그룹은 앞 두자리 숫자 오름차순(동일시 문자열 오름차순)
    private var sortedEntries: [RootEntry] {
        // 1) Group by exact mapped_rootpart value (no string comparison across groups)
        let groups = Dictionary(grouping: entries, by: { rootPartValue($0) })

        // 2) Order groups by the two-digit numeric prefix of mapped_rootpart (ascending)
        let orderedGroupKeys = groups.keys.sorted { a, b in
            let na = twoDigitPrefixNumber(a)
            let nb = twoDigitPrefixNumber(b)
            if na != nb { return na < nb }
            // Fallback: stable string order to keep determinism when numbers are equal/missing
            return a < b
        }

        // 3) Within each group, order by wordno ascending (then by word for stability)
        var result: [RootEntry] = []
        for key in orderedGroupKeys {
            var arr = groups[key] ?? []
            arr.sort { lhs, rhs in
                let wl = wordnoValue(lhs)
                let wr = wordnoValue(rhs)
                if wl != wr { return wl < wr }
                return lhs.word < rhs.word
            }
            result.append(contentsOf: arr)
        }
        return result
    }
    
    // 정렬 캐시 갱신: mapped_rootpart별 그룹 → 각 그룹 내 wordno 오름차순 → 그룹은 앞 두자리 숫자 오름차순(동일시 문자열 오름차순)
    private func recomputeSorted() {
        // Group by exact mapped_rootpart value
        let groups = Dictionary(grouping: entries, by: { rootPartValue($0) })

        // Sort group keys by two-digit numeric prefix (ascending), fallback to string
        let orderedGroupKeys = groups.keys.sorted { a, b in
            let na = twoDigitPrefixNumber(a)
            let nb = twoDigitPrefixNumber(b)
            if na != nb { return na < nb }
            return a < b
        }

        // For each group, sort by wordno ascending (then by word for stability)
        var acc: [RootEntry] = []
        for key in orderedGroupKeys {
            var arr = groups[key] ?? []
            arr.sort { lhs, rhs in
                let wl = wordnoValue(lhs)
                let wr = wordnoValue(rhs)
                if wl != wr { return wl < wr }
                return lhs.word < rhs.word
            }
            acc.append(contentsOf: arr)
        }

        // Update cache
        sortedCache = acc
    }
    private func firstIntField(in entry: RootEntry, caseInsensitive candidates: [String]) -> Int? {
        let mirror = Mirror(reflecting: entry)
        for name in candidates {
            if let child = mirror.children.first(where: { ($0.label ?? "").caseInsensitiveCompare(name) == .orderedSame }) {
                if let v = unwrap(child.value) as? Int { return v }
            }
        }
        return nil
    }

    private func wordnoValue(_ entry: RootEntry) -> Int {
        // 1) Int 타입 우선
        if let v: Int = firstIntField(in: entry, caseInsensitive: ["wordno", "WordNo", "wordNo"]) { return v }
        // 2) String 타입일 경우 숫자로 변환 시도, 실패 시 최댓값으로 처리하여 뒤로 보냄
        if let s = firstStringField(in: entry, caseInsensitive: ["wordno", "WordNo", "wordNo"]) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return Int(trimmed) ?? Int.max
        }
        // 3) 필드가 없으면 뒤로 정렬
        return Int.max
    }
    // MARK: - Helper to fetch mapped_rootpart (case-insensitive)
    private func rootPartValue(_ entry: RootEntry) -> String {
        return (firstStringField(in: entry, caseInsensitive: ["mapped_rootpart", "mappedRootPart", "rootpart", "rootPart"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// rootpart 정규화(한글 NFC + 공백 트리밍 + 제로폭 제거 + 소문자)
    private func normalizedRootPart(_ entry: RootEntry) -> String {
        let raw = rootPartValue(entry)
        let nfc = raw.precomposedStringWithCanonicalMapping
        let noZW = nfc.replacingOccurrences(of: "\u{200B}", with: "") // zero-width space 제거
        return noZW
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }
    /// 앞의 두 자리 숫자(00~99)를 정수로 파싱. 없으면 Int.max(후순위)
    /// 앞의 두 자리 숫자(00~99)를 정수로 파싱. 없으면 Int.max(후순위)
    private func twoDigitPrefixNumber(_ s: String) -> Int {
        let nfc = s.precomposedStringWithCanonicalMapping
        let trimmed = nfc.trimmingCharacters(in: .whitespacesAndNewlines)
        var digits: [Int] = []
        for ch in trimmed {
            if let v = ch.wholeNumberValue {           // 전각/라틴 숫자 모두 지원
                digits.append(v)
                if digits.count == 2 { break }
            } else if digits.isEmpty && ch.unicodeScalars.allSatisfy({ CharacterSet.whitespacesAndNewlines.contains($0) }) {
                continue // 선행 공백 무시
            } else if digits.isEmpty {
                // 숫자 전에 다른 문자가 오면 실패
                return Int.max
            } else {
                // 숫자 뒤 비숫자 → 중단
                break
            }
        }
        return (digits.count == 2) ? (digits[0] * 10 + digits[1]) : Int.max
    }

    /// 그룹 문자열 추출 (case-insensitive)
    private func groupValue(_ entry: RootEntry) -> String {
        return (firstStringField(in: entry, caseInsensitive: ["group", "Group", "mapped_group", "groupNm", "groupnm"]) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 그룹 정렬키(앞 두자리 숫자). 없으면 Int.max(후순위)
    private func groupNumber(_ entry: RootEntry) -> Int {
        let g = groupValue(entry)
        if !g.isEmpty { return twoDigitPrefixNumber(g) }
        // 그룹이 비어있다면 rootpart의 앞 두자리로 보조 정렬
        return twoDigitPrefixNumber(rootPartValue(entry))
    }

    /// rootpart 정렬키(앞 두자리 숫자). 없으면 Int.max
    private func rootPartNumber(_ entry: RootEntry) -> Int {
        return twoDigitPrefixNumber(rootPartValue(entry))
    }
    
    
    // MARK: - 핵심문구 학습완료 저장/조회 (UserDefaults, wordno 기준)
    private var completedWordnoStoreKey: String { "KeyPhraseCompletedWordnos" }

    private func loadCompletedWordnos() -> Set<Int> {
        let arr = UserDefaults.standard.array(forKey: completedWordnoStoreKey) as? [Int] ?? []
        return Set(arr)
    }

    private func saveCompletedWordnos(_ set: Set<Int>) {
        UserDefaults.standard.set(Array(set), forKey: completedWordnoStoreKey)
    }

    private func markCompleted(wordno: Int) {
        guard wordno != Int.max else { return }
        var s = loadCompletedWordnos()
        s.insert(wordno)
        saveCompletedWordnos(s)
    }

    private func isCompleted(wordno: Int) -> Bool {
        loadCompletedWordnos().contains(wordno)
    }    // 현재 단어 안전 접근
    // MARK: - (보강) word 문자열 키 기반 학습완료 저장/조회 (wordno 부재 시 폴백)
    private var completedWordStoreKey: String { "KeyPhraseCompletedWords" }
    private func loadCompletedWords() -> Set<String> {
        let arr = UserDefaults.standard.array(forKey: completedWordStoreKey) as? [String] ?? []
        return Set(arr)
    }
    private func saveCompletedWords(_ set: Set<String>) {
        UserDefaults.standard.set(Array(set), forKey: completedWordStoreKey)
    }
    private func markCompleted(word: String) {
        var s = loadCompletedWords()
        s.insert(word)
        saveCompletedWords(s)
    }
    private func isCompleted(word: String) -> Bool {
        loadCompletedWords().contains(word)
    }

    private var currentEntry: RootEntry? {
        var list = sortedCache
        if list.isEmpty {
            recomputeSorted()
            list = sortedCache
        }
        guard !list.isEmpty && currentWordIndex >= 0 && currentWordIndex < list.count else { return nil }
        return list[currentWordIndex]
    }

    // Helper: Exposes a stable key for the current entry (used to force-refresh views when the index stays the same)
    private var currentEntryKey: String {
        guard let e = currentEntry else { return "nil" }
        let wn = wordnoValue(e)
        return (wn == Int.max) ? "x|\(e.word)" : "\(wn)|\(e.word)"
    }
    
    // MARK: - 헤더 그리드 행 헬퍼 (타입체크 간소화)
    @ViewBuilder
    private func headerFirstRow(_ mappedRootWord1: String, _ matched: String, _ rootMean: String) -> some View {
        GridRow {
            // 콜론 앞(파랑) 셀
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(mappedRootWord1.isEmpty ? matched : mappedRootWord1)")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.blue)
                Text(" - \(matched) ")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.blue)
            }
            // 콜론 셀
            Text(":")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(.secondary)
            // 콜론 뒤(보조색) 셀
            Text(rootMean)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private func headerSecondRow(_ showWord: Bool, _ examWordFull: String, _ prefixStr: String, _ anchorStr: String, _ showMeaning: Bool, _ examMeaning: String, _ isBasic: Bool) -> some View {
        GridRow {
            // 콜론 앞(파랑) 셀
            HStack(spacing: 0) {
                if showWord {
                    if !prefixStr.isEmpty && !anchorStr.isEmpty {
                        Text(prefixStr)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(.blue)
                        Text(anchorStr)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.blue)
                    } else {
                        Text(examWordFull)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.blue)
                    }
                } else {
                    Text("") // 빈 셀로 폭 고정
                }
            }
            // 콜론 셀
            Text(showMeaning ? ":" : "")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(.secondary)
            // 콜론 뒤(보조색) 셀
            Text(showMeaning ? examMeaning : "")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
        }
        .opacity(isBasic ? 0 : 1)
    }

    // MARK: - 상단 고정 헤더
    private func stickyHeader(entry: RootEntry) -> some View {
        // ── (1) 정렬용 데이터 준비: result builder 밖에서 계산(컴파일러 오류 방지)
        let matched = entry.matched_worddiv_f
        let rootMean = entry.mapped_rootmean

        // 기준 단어: 실제 단어 필드 사용
        let baseWordLC = entry.word.lowercased()
        // mapped_rootword1 for line 1 display
        let mappedRootWord1 = entry.mapped_rootword1 ?? ""

        // 예시 단어/뜻: 우선 (대소문자 무시) WordExam/wordExam/wordexam & WordKExam/wordKExam/wordkexam → 폴백 mapped_rootexam/mapped_rootkexam
        let examWordFull: String = {
            if let w = firstStringField(in: entry, caseInsensitive: ["WordExam","wordExam","wordexam"])?.trimmingCharacters(in: .whitespacesAndNewlines),
               !w.isEmpty { return w }
            return (entry.mapped_rootexam ?? "")
        }()
        let examMeaning: String = {
            if let w = firstStringField(in: entry, caseInsensitive: ["WordKExam","wordKExam","wordkexam"])?.trimmingCharacters(in: .whitespacesAndNewlines),
               !w.isEmpty { return w }
            return (entry.mapped_rootkexam ?? "")
        }()
        let examWordLC = examWordFull.lowercased()

        // 기준 단어와 예시 단어 사이의 가장 긴 공통 부분(최대 6, 최소 2)을 찾음
        let anchor: String = {
            let key = (entry.mapped_rootword1 ?? "").lowercased()
            if !key.isEmpty, examWordLC.contains(key) { return key }
            return Self.findLongestAnchor(in: baseWordLC, against: examWordLC, maxLen: 6, minLen: 2)
        }()

        // 예시 단어(원문)에서 공통 부분의 range(대소문자 무시)를 구해 prefix/anchor 분해
        var prefixStr = ""
        var anchorStr = ""
        if !anchor.isEmpty, let r = examWordFull.range(of: anchor, options: String.CompareOptions.caseInsensitive) {
            prefixStr = String(examWordFull[..<r.lowerBound])   // 예: "pre"
            anchorStr = String(examWordFull[r])                 // 예: "vent"
        }

        // 표시 여부: Step C에서 상단 예시 줄 숨김(hideHeaderExample) 및 값 존재 여부를 고려
        let hasWord = !examWordFull.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasMeaning = !examMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let showWord = !hideHeaderExample && hasWord
        let showMeaning = !hideHeaderExample && hasMeaning
        let isBasic = (mode == .basic)
        // ── (2) UI
        return VStack {
            if let matched, let rootMean {
                HStack(alignment: .top, spacing: 8) {
                    // 왼쪽: 두 줄 텍스트(정의 / 예시)
                    VStack(alignment: .leading, spacing: 5) {
                        // [상단고정헤더 1/2줄 콜론 정렬] Grid 사용으로 두 줄의 콜론을 같은 세로선에 정렬
                        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 2) {
                            headerFirstRow(mappedRootWord1, matched, rootMean)
                            headerSecondRow(showWord, examWordFull, prefixStr, anchorStr, showMeaning, examMeaning, isBasic)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 78, alignment: .top)
                }
                .padding(.horizontal, 12) // 좌우 여백
                .padding(.vertical, 8)
                .background(Color(UIColor.systemBackground))
                .overlay(
                    Rectangle()
                        .frame(height: 0.5)
                        .foregroundColor(.gray.opacity(0.3)),
                    alignment: .bottom
                )
            }
        }
        .frame(height: Layout.Header.height, alignment: .top)
    }

    /// 기준 문자열 a에서 길이가 긴 것부터 부분 문자열을 뽑아 b에 포함되는 가장 긴 공통 부분을 찾습니다.
    /// - Parameters:
    ///   - a: 기준 문자열(예: mapped_rootword1, 소문자화 권장)
    ///   - b: 비교 문자열(예: mapped_rootexam, 소문자화 권장)
    ///   - maxLen: 탐색 최대 길이
    ///   - minLen: 탐색 최소 길이(기본 2)
    /// - Returns: 가장 긴 공통 부분 문자열(없으면 빈 문자열)
    private static func findLongestAnchor(in a: String, against b: String, maxLen: Int, minLen: Int = 2) -> String {
        let aChars = Array(a)
        guard aChars.count >= minLen, b.count >= minLen else { return "" }
        let upper = min(aChars.count, maxLen)
        for len in stride(from: upper, through: minLen, by: -1) {
            if aChars.count < len { continue }
            for i in 0...(aChars.count - len) {
                let sub = String(aChars[i..<(i+len)])
                if b.contains(sub) { return sub }
            }
        }
        return ""
    }





    // 케이스-인식 없이 구조체 필드에서 문자열을 안전하게 읽기 위한 리플렉션 헬퍼
    private func firstStringField(in entry: RootEntry, caseInsensitive candidates: [String]) -> String? {
        let mirror = Mirror(reflecting: entry)
        for name in candidates {
            if let child = mirror.children.first(where: { ($0.label ?? "").caseInsensitiveCompare(name) == .orderedSame }) {
                if let v = unwrap(child.value) as? String { return v }
            }
        }
        return nil
    }

    private func unwrap(_ any: Any) -> Any? {
        let m = Mirror(reflecting: any)
        if m.displayStyle != .optional { return any }
        return m.children.first?.value
    }

    // MARK: - 선택_s 우선 표시 헬퍼
    private func pickSelectedOrDB(_ selected: String?, _ db: String?) -> String? {
        let s = selected?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let s, !s.isEmpty { return s }
        let d = db?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let d, !d.isEmpty { return d }
        return nil
    }

    private func dbEng(_ entry: RootEntry, _ idx: Int) -> String? {
        entry.getLongExamples(for: idx)?.eng
    }

    private func dbKor(_ entry: RootEntry, _ idx: Int) -> String? {
        entry.getLongExamples(for: idx)?.kor
    }

    private func engDisplay(entry: RootEntry, meaningIndex: Int) -> String {
        switch meaningIndex {
        case 1: return pickSelectedOrDB(entry.wordexam1_s, dbEng(entry, 1)) ?? ""
        case 2: return pickSelectedOrDB(entry.wordexam2_s, dbEng(entry, 2)) ?? ""
        case 3: return pickSelectedOrDB(entry.wordexam3_s, dbEng(entry, 3)) ?? ""
        case 4: return pickSelectedOrDB(entry.wordexam4_s, dbEng(entry, 4)) ?? ""
        default: return pickSelectedOrDB(nil, dbEng(entry, meaningIndex)) ?? ""
        }
    }

    private func korDisplay(entry: RootEntry, meaningIndex: Int) -> String {
        switch meaningIndex {
        case 1: return pickSelectedOrDB(entry.wordkexam1_s, dbKor(entry, 1)) ?? ""
        case 2: return pickSelectedOrDB(entry.wordkexam2_s, dbKor(entry, 2)) ?? ""
        case 3: return pickSelectedOrDB(entry.wordkexam3_s, dbKor(entry, 3)) ?? ""
        case 4: return pickSelectedOrDB(entry.wordkexam4_s, dbKor(entry, 4)) ?? ""
        default: return pickSelectedOrDB(nil, dbKor(entry, meaningIndex)) ?? ""
        }
    }
    // MARK: - 기본형 박스 헬퍼 (타입체크 부담 분산)
    @ViewBuilder
    private func basicEngBox(entry: RootEntry, engDisplayText: String, engSelectableText: String) -> some View {
        Group {
            if allowSelectionInBasic {
                let onChange: (String) -> Void = { selectedText in
                    let newEng = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !newEng.isEmpty else { return }
                    let currentKor = selectedKeyPhrase?.kor ?? ""
                    selectedKeyPhrase = (eng: newEng, kor: currentKor)
                    if !currentKor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        immediateActivate(within: Layout.Timing.activationDeadline)
                        let payload = (eng: newEng, kor: currentKor)
                        DispatchQueue.main.asyncAfter(deadline: .now() + Layout.Timing.selectionPersistDelay) {
                            saveSelectedKeyPhrase(payload)
                        }
                    }
                }
                let onQuick: (String) -> Void = { _ in
                    let hasKor = !(selectedKeyPhrase?.kor ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    if hasKor { immediateActivate(within: Layout.Timing.activationDeadline) }
                }
                TextSelectionBox(
                    text: engSelectableText,
                    backgroundColor: .blue.opacity(0.05),
                    onSelectionChange: onChange,
                    secondTapHighlightDelay: Layout.Timing.selectionHighlightDelay,
                    onQuickSelect: onQuick
                )
                .frame(height: Layout.KeyPhrase.selectionBoxH)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    Text(engDisplayText)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: Layout.KeyPhrase.selectionBoxH)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.blue.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.blue.opacity(0.2), lineWidth: 1)
        )
        .frame(height: Layout.KeyPhrase.selectionBoxH)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func basicKorBox(entry: RootEntry, korDisplayText: String, korSelectableText: String) -> some View {
        Group {
            if allowSelectionInBasic {
                let onChange: (String) -> Void = { selectedText in
                    let newKor = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !newKor.isEmpty else { return }
                    let currentEng = selectedKeyPhrase?.eng ?? ""
                    selectedKeyPhrase = (eng: currentEng, kor: newKor)
                    if !currentEng.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        immediateActivate(within: Layout.Timing.activationDeadline)
                        let payload = (eng: currentEng, kor: newKor)
                        DispatchQueue.main.asyncAfter(deadline: .now() + Layout.Timing.selectionPersistDelay) {
                            saveSelectedKeyPhrase(payload)
                        }
                    }
                }
                let onQuick: (String) -> Void = { _ in
                    let hasEng = !(selectedKeyPhrase?.eng ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    if hasEng { immediateActivate(within: Layout.Timing.activationDeadline) }
                }
                TextSelectionBox(
                    text: korSelectableText,
                    backgroundColor: .orange.opacity(0.05),
                    onSelectionChange: onChange,
                    secondTapHighlightDelay: Layout.Timing.selectionHighlightDelay,
                    onQuickSelect: onQuick
                )
                .frame(height: Layout.KeyPhrase.selectionBoxH)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    Text(korDisplayText)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: Layout.KeyPhrase.selectionBoxH)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.orange.opacity(0.25), lineWidth: 1)
        )
        .frame(height: Layout.KeyPhrase.selectionBoxH)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - 기본형: 핵심구문 보기 전용 + 토글로 선택 전환
    @ViewBuilder
    private func basicCorePhrasesView(entry: RootEntry, meaning: String) -> some View {
        // 표시할 텍스트 준비: 선택값이 있으면 우선, 없으면 DB의 예문 사용
        let engPersisted = engDisplay(entry: entry, meaningIndex: currentMeaningIndex)
        let korPersisted = korDisplay(entry: entry, meaningIndex: currentMeaningIndex)
        let eng: String = {
            let sel = (selectedKeyPhrase?.eng ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return sel.isEmpty ? engPersisted : sel
        }()
        let kor: String = {
            let sel = (selectedKeyPhrase?.kor ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return sel.isEmpty ? korPersisted : sel
        }()

        // 예문 원문(선택 모드에서 사용)
        let examples = entry.getLongExamples(for: currentMeaningIndex)
        let engText = examples?.eng ?? engPersisted
        let korText = examples?.kor ?? korPersisted

        VStack(spacing: 12) {
            HStack {
                Spacer()
                Button(action: {
                    if allowSelectionInBasic {
                        // 편집 종료: 영/한 핵심문구가 모두 선택되어야 완료
                        let engSel = (selectedKeyPhrase?.eng ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let korSel = (selectedKeyPhrase?.kor ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        if !engSel.isEmpty && !korSel.isEmpty {
                            // 저장하고 편집 종료 → 다음 단어 버튼 활성화
                            saveSelectedKeyPhrase((eng: engSel, kor: korSel))
                            allowSelectionInBasic = false
                        } else {
                            // 하나라도 비었으면 완료 불가: 가벼운 햅틱으로 알림
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                    } else {
                        // 편집 시작 → 다음 단어 비활성화
                        allowSelectionInBasic = true
                    }
                }) {
                    Text(allowSelectionInBasic ? "완료" : "수정")
                    // (나머지 스타일 코드는 그대로)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)

            // 파란색 박스: 영어 핵심 문구 (기본형도 고정 높이 적용)
            basicEngBox(entry: entry, engDisplayText: eng, engSelectableText: engText)

            // 살구색 박스: 한글 핵심 문구 (기본형도 고정 높이 적용)
            basicKorBox(entry: entry, korDisplayText: kor, korSelectableText: korText)
        }
        // 회색 박스 컨테이너도 기본형에서 고정 규격 적용
        .frame(minHeight: Layout.Card.fixedMinHeight, alignment: .top)
        .padding(Layout.Card.inner)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(UIColor.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.15), lineWidth: 1)
        )
        .padding(.horizontal, Layout.Card.outerH)
    }
    // MARK: - 조각 단위 뷰
    // 목표 레이아웃 예시:
    //   [큰조각들 가로 배치]  ad    vent   → 옴, 도착
    //                          to.   come
    //
    // 요구 사항 반영:
    // 1) 큰 조각(text) 아래에 "작은 뜻(subLabel)"이 세로로 고정 배치된다.
    // 2) "→ 옴, 도착(trailingMeaning)"은 마지막 조각의 오른쪽에만 가로로 붙는다.
    //    즉, 마지막 조각(예: vent)이 차지한 가로폭 뒤에서 시작되도록 배치.
    // 3) 글자 스타일/색/여백은 아래 기본값을 사용하되 필요시 쉽게 조절 가능.
    //
    // 스타일 기본값(필요 시 조절):
    // - 큰 조각 글자: .system(size: 48, weight: bold/heavy) / 매칭되면 파랑, 아니면 기본색
    // - 작은 뜻(subLabel): .caption2, 보조색(.secondary 또는 .gray)
    // - → 전체 뜻(trailingMeaning): .caption, semibold, .teal
    // - 가로 간격(spacing): 12pt (조각과 → 사이 기본 간격)
    // - 수직 간격: 조각과 작은 뜻 사이 2pt
    //
    // 배치 설명:
    // - 반환 타입을 HStack으로 바꿔 "마지막 조각일 때만 오른쪽에 의미"를 붙인다.
    // - HStack(alignment: .top)으로 맞춰서 → 텍스트의 윗선이 마지막 큰 조각의 윗선과 맞도록 정렬.
    // - 작은 뜻은 각 조각의 VStack 안에 들어가 "조각 바로 아래"에 고정된다.
    //
    private func wordFragment(
        text: String,
        subLabel: String?,         // 각 조각의 작은 뜻 (예: "to", "come")
        isHighlighted: Bool,       // 매칭 조각 여부 (색/굵기 강조)
        isLast: Bool,              // 마지막 조각 여부 (마지막일 때만 → 의미 표시)
        trailingMeaning: String?   // 전체 뜻 (예: "옴, 도착")
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {   // ← 조각과 → 사이 가로 간격 기본 12pt
            // (1) 조각 + 작은 뜻 (세로 스택)
            VStack(alignment: .leading, spacing: 2) {                 // ← 조각과 작은 뜻 사이 수직 간격 2pt
                // 큰 글자(조각)
                // [예시] "ad"는 일반색, "vent"는 매칭되면 파랑+Bold
                Text(text)
                    .font(.system(size: 48, weight: isHighlighted ? .bold : .heavy))
                    .foregroundStyle(isHighlighted ? .blue : .primary)
                    .lineLimit(2)                // 길면 두 줄로 내려쓰기
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true) // 래핑 허용, 높이는 내용에 맞춤
                    .layoutPriority(1)           // 오른쪽 요소보다 공간 우선
                    .allowsTightening(true)
                    .transition(.opacity)

                // 작은 뜻: 각 조각 바로 아래 고정
                // [예시] subLabel = "to" 또는 "come" → "to" 형태로 점 없이
                if let sub = subLabel, !sub.isEmpty {
                    Text(sub)
                        .font(.caption2)                 // 작은 폰트 (≈11pt)
                        .foregroundStyle(.secondary)     // 보조색(회색 톤)
                        .lineLimit(1)                    // 한 줄 유지
                        .fixedSize(horizontal: true, vertical: false)
                }
            }

            // (2) 마지막 조각일 때만 오른쪽에 전체 뜻 표시
            //     요구: "come 이 여백을 차지한 후 → 옴, 도착" 이 오도록.
            //     → HStack 안에서 조각 VStack 다음에 배치하면 자연스럽게 그 효과가 난다.
            if isLast, let trailing = trailingMeaning, !trailing.isEmpty {
                Text("→ \(trailing)")                    // 예: "→ 옴, 도착"
                    .font(.caption)                      // 조각의 작은 뜻보다 한 단계 큼
                    .fontWeight(.semibold)               // 약한 강조
                    .foregroundStyle(.secondary)              // 색상 구분
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)                    // 윗선 정렬 미세보정 (필요 없다면 0으로)
                    // .padding(.leading, 2)             // 조각과 → 사이 간격 미세 조정용
                    // 정렬 설명:
                    // - HStack(alignment: .top) 이므로 기본은 윗선 맞춤.
                    // - 큰 글자 높이가 커서 느낌이 어긋나면 .padding(.top, n)로 미세 조정.
            }
        }
        // 바깥 여백 (리스트/스크롤 컨테이너에서 통일된 좌우 여백을 주고 싶을 때)
        .padding(.horizontal, 0)  // 상위 컨테이너에서 이미 여백을 준다면 0 유지
    } // MARK: - 학습 섹션(핵심 구문 선택)
    private func learningSection(entry: RootEntry, meaning: String) -> some View {
        VStack(spacing: 16) { // 내부 섹션 간격 16
            HStack {
                Text("핵심 문구를 선택하세요")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 8)

            // 예문 카드 (항상 같은 레이아웃 유지: 내용만 변경)
            let examples = entry.getLongExamples(for: currentMeaningIndex)
            let engText = examples?.eng ?? ""
            let korText = examples?.kor ?? ""

            // 선택 표시 라인에서 사용할 사전 계산 값(복잡한 중첩 표현식 방지)
            let selectedEngDisplay: String? = {
                let s = (selectedKeyPhrase?.eng ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { return s }
                let persisted = engDisplay(entry: entry, meaningIndex: currentMeaningIndex)
                return persisted.isEmpty ? nil : persisted
            }()

            let selectedKorDisplay: String? = {
                let s = (selectedKeyPhrase?.kor ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { return s }
                let persisted = korDisplay(entry: entry, meaningIndex: currentMeaningIndex)
                return persisted.isEmpty ? nil : persisted
            }()

            VStack(spacing: 12) {
                Group {
                    // 영어 예문 블록 (항상 렌더링)
                    VStack(spacing: 6) {
                        // 현재 선택됨(영) 표시 라인
                        HStack {
                            Text("✅ 선택됨:")
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                            if let s = selectedEngDisplay {
                                Text(s)
                                    .font(.caption2)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.blue)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            } else {
                                Text("(아직 선택되지 않음)")
                                    .font(.caption2)
                                    .foregroundStyle(.gray)
                                    .italic()
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                        .frame(height: Layout.Meaning.selectionLineH)

                        // 텍스트 선택 박스(영문)
                        TextSelectionBox(
                            text: engText,
                            backgroundColor: .blue.opacity(0.05),
                            onSelectionChange: { selectedText in
                                guard !selectedText.isEmpty else { return }
                                let newEng = selectedText
                                let currentKor = selectedKeyPhrase?.kor ?? ""
                                selectedKeyPhrase = (eng: newEng, kor: currentKor)
                                if !newEng.isEmpty && !currentKor.isEmpty {
                                    // 즉시 활성화 + 300ms 워치독 보장
                                    immediateActivate(within: Layout.Timing.activationDeadline)
                                    // 저장은 다음 프레임 이후에 실행하여 UI 반영을 방해하지 않음
                                    let payload = (eng: newEng, kor: currentKor)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + Layout.Timing.selectionPersistDelay) {
                                        saveSelectedKeyPhrase(payload)
                                    }
                                }
                            },
                            secondTapHighlightDelay: Layout.Timing.selectionHighlightDelay,
                            onQuickSelect: { _ in
                                // 반대편(한글)이 이미 선택되어 있으면 버튼을 즉시 활성화
                                let hasKor = !(selectedKeyPhrase?.kor ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                if hasKor {
                                    immediateActivate(within: Layout.Timing.activationDeadline)
                                }
                            }
                        )
                        .frame(height: Layout.KeyPhrase.selectionBoxH)
                        .id("eng-\(currentWordIndex)-\(currentMeaningIndex)-\(currentEntryKey)")
                    }

                    // 한국어 해석 블록 (항상 렌더링)
                    VStack(spacing: 6) {
                        // 현재 선택됨(한) 표시 라인
                        HStack {
                            Text("✅ 선택됨:")
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                            if let s = selectedKorDisplay {
                                Text(s)
                                    .font(.caption2)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.orange)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            } else {
                                Text("(아직 선택되지 않음)")
                                    .font(.caption2)
                                    .foregroundStyle(.gray)
                                    .italic()
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                        .frame(height: Layout.Meaning.selectionLineH)

                        // 텍스트 선택 박스(한글)
                        TextSelectionBox(
                            text: korText,
                            backgroundColor: .orange.opacity(0.05),
                            onSelectionChange: { selectedText in
                                guard !selectedText.isEmpty else { return }
                                let newKor = selectedText
                                let currentEng = selectedKeyPhrase?.eng ?? ""
                                selectedKeyPhrase = (eng: currentEng, kor: newKor)
                                if !currentEng.isEmpty && !newKor.isEmpty {
                                    // 즉시 활성화 + 300ms 워치독 보장
                                    immediateActivate(within: Layout.Timing.activationDeadline)
                                    // 저장은 다음 프레임 이후에 실행하여 UI 반영을 방해하지 않음
                                    let payload = (eng: currentEng, kor: newKor)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + Layout.Timing.selectionPersistDelay) {
                                        saveSelectedKeyPhrase(payload)
                                    }
                                }
                            },
                            secondTapHighlightDelay: Layout.Timing.selectionHighlightDelay,
                            onQuickSelect: { _ in
                                // 반대편(영어)이 이미 선택되어 있으면 버튼을 즉시 활성화
                                let hasEng = !(selectedKeyPhrase?.eng ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                if hasEng {
                                    immediateActivate(within: Layout.Timing.activationDeadline)
                                }
                            }
                        )
                        .frame(height: Layout.KeyPhrase.selectionBoxH)
                        .id("kor-\(currentWordIndex)-\(currentMeaningIndex)-\(currentEntryKey)")
                    }
                }
            }
        }
        .padding(Layout.Card.inner)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(UIColor.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.15), lineWidth: 1)
        )
        .padding(.horizontal, Layout.Card.outerH)
    }
    
    // MARK: - 네비게이션 버튼
    private func navigationButtons(entry: RootEntry) -> some View {
        VStack(spacing: 8) { // 버튼 그룹 간격 8
            /*
             ─────────────────────────────────────────────────────────────
             [네비게이션 버튼 고정 레이아웃 가이드]
             • 비활성화(controlsDisabled = true)와 활성화(false) 모두 동일한 "자리"(Y 좌표)를 사용합니다.
             • 버튼 크기: 세로 높이 navButtonHeight(기본 28pt) — 기존 대비 약 1/2.
             • 버튼줄(HStack) 높이: navRowReservedHeight(기본 36pt) — 상태가 바뀌어도 동일.
             • 섹션 최소 높이(라벨+버튼 포함): navSectionReservedMinHeight(기본 56pt).
             ─────────────────────────────────────────────────────────────
             */
            let controlsDisabled = (mode == .basic) ? allowSelectionInBasic : showingSelection

            // 의미 위치 계산
            let indexes = entry.wordMeans.map { $0.index }.sorted()
            let count = indexes.count
            let pos = indexes.firstIndex(of: currentMeaningIndex) ?? 0
            let isLastMeaning = count > 0 ? (pos == count - 1) : false

            // 현재 위치 라벨: 작은 회색 텍스트 (의미가 2개 이상일 때만 표시)
            if count > 1 {
                HStack {
                    Text("의미 \(pos + 1)/\(count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 8)
            }

            if count > 1 && !isLastMeaning {
                // ─────────────────────────────────────────────────────────
                // [의미 네비게이션 버튼줄]
                // • 위치: 화면 하단 고정 영역 내 동일 Y 좌표(상하 이동 없음)
                // • 버튼: 좌측(이전 의미) / 우측(다음 의미)
                // • 크기: 각 버튼 높이 navButtonHeight, 버튼줄 고정 높이 navRowReservedHeight
                // • 여백: 좌/우 바깥 여백 없음(HStack이 상위 .padding 처리)
                //   (버튼 내부 텍스트 여백은 시스템 기본에 따름)
                // ─────────────────────────────────────────────────────────
                HStack(spacing: 8) {
                    Button("이전 의미") {
                        moveMeaningIndex(-1)
                    }
                    .disabled(controlsDisabled)
                    .font(.footnote)
                    .foregroundStyle(controlsDisabled ? Color.secondary : Color.white)
                    .frame(maxWidth: .infinity, minHeight: Layout.Buttons.height, maxHeight: Layout.Buttons.height)
                    .background(controlsDisabled ? Color.gray : Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button("다음 의미") {
                        moveMeaningIndex(1)
                    }
                    .disabled(controlsDisabled)
                    .font(.footnote)
                    .foregroundStyle(controlsDisabled ? Color.secondary : Color.white)
                    .frame(maxWidth: .infinity, minHeight: Layout.Buttons.height, maxHeight: Layout.Buttons.height)
                    .background(controlsDisabled ? Color.gray : Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .animation(nil, value: showingSelection)
                .frame(height: Layout.Buttons.rowHeight)
            } else {
                // ─────────────────────────────────────────────────────────
                // [단어 네비게이션 버튼줄]
                // • 위치: 위와 동일한 고정 Y 좌표
                // • 버튼: 좌측(이전 단어) / 우측(다음 단어 또는 학습 완료)
                // • 크기: 각 버튼 높이 navButtonHeight, 버튼줄 고정 높이 navRowReservedHeight
                // • 여백: 좌/우 바깥 여백 없음
                // ─────────────────────────────────────────────────────────
                HStack(spacing: 8) {
                    Button("이전 단어") {
                        moveToPreviousWord()
                    }
                    .disabled(controlsDisabled)
                    .font(.footnote)
                    .foregroundStyle(controlsDisabled ? Color.secondary : Color.white)
                    .frame(maxWidth: .infinity, minHeight: Layout.Buttons.height, maxHeight: Layout.Buttons.height)
                    .background(controlsDisabled ? Color.gray : Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button(hasNextWord() ? "다음 단어" : "학습 완료") {
                        // 먼저 현재 단어를 '완료'로 기록(영/한 선택이 모두 되어 있을 때만 반영)
                        markIfCompletedForCurrentWord()
                        if hasNextWord() { moveToNextWord() }
                    }
                    .disabled(controlsDisabled)
                    .font(.footnote)
                    .foregroundStyle(controlsDisabled ? Color.secondary : Color.white)
                    .frame(maxWidth: .infinity, minHeight: Layout.Buttons.height, maxHeight: Layout.Buttons.height)
                    .background(controlsDisabled ? Color.gray : Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .animation(nil, value: showingSelection)
                .frame(height: Layout.Buttons.rowHeight)
            }
        }
        // 섹션 전체 높이 고정(의미 라벨 유무/버튼줄 상태에 관계없이 동일)
        .frame(minHeight: Layout.Buttons.sectionMinHeight)
    }
    
    // MARK: - 헬퍼 함수들
    
    /// 현재 의미 문자열 반환
    private func getCurrentMeaning(entry: RootEntry) -> String? {
        entry.wordMeans.first { $0.index == currentMeaningIndex }?.meaning
    }
    
    /// 의미 인덱스 이동(경계 체크 + 이동 시 선택 초기화)
    private func moveMeaningIndex(_ delta: Int) {
        guard let entry = currentEntry else { return }
        let indexes = entry.wordMeans.map { $0.index }.sorted()
        guard !indexes.isEmpty else { return }
        if let pos = indexes.firstIndex(of: currentMeaningIndex) {
            let newPos = pos + delta
            if newPos >= 0 && newPos < indexes.count {
                currentMeaningIndex = indexes[newPos]
                resetSelection() // 의미 바뀌면 선택 초기화
                refreshActivationStateForCurrent()
            }
        }
    }
    
    private func hasNextWord() -> Bool { currentWordIndex + 1 < sortedCache.count }
    /// 현재 단어를 '학습완료'로 마킹(조건: 현재 세션에서 영/한 중심구문을 모두 선택했을 때)
    private func markIfCompletedForCurrentWord() {
        // 현재 엔트리가 없으면 종료
        guard let entry = currentEntry else { return }

        // 기본 모드에서는 영/한 예문이 모두 있어야 완료 처리
        if mode == .basic {
            let engTrim: String
            let korTrim: String
            if let sel = selectedKeyPhrase {
                engTrim = sel.eng.trimmingCharacters(in: .whitespacesAndNewlines)
                korTrim = sel.kor.trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                engTrim = engDisplay(entry: entry, meaningIndex: currentMeaningIndex).trimmingCharacters(in: .whitespacesAndNewlines)
                korTrim = korDisplay(entry: entry, meaningIndex: currentMeaningIndex).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard !engTrim.isEmpty, !korTrim.isEmpty else { return }
        }
        // 핵심구문 선택 모드(mode != .basic)에서는 영/한 예문 중 하나라도 없어도 완료 처리

        // 완료 캐시 업데이트 (wordno 우선, 없으면 word 문자열 키)
        let wn = wordnoValue(entry)
        if wn != Int.max {
            if !completedWordnosCache.contains(wn) {
                completedWordnosCache.insert(wn)
                saveCompletedWordnos(completedWordnosCache)
            }
        } else {
            if !completedWordsCache.contains(entry.word) {
                completedWordsCache.insert(entry.word)
                saveCompletedWords(completedWordsCache)
            }
        }

        // 정렬 갱신
        recomputeSorted()
    }
    

    private func moveToNextWord() {
        var txn = Transaction()
        txn.disablesAnimations = true

        // Capture current entry & keys before we mutate caches
        guard let current = currentEntry else { return }
        let currentWn = wordnoValue(current)
        let currentPart = normalizedRootPart(current)

        // After markIfCompletedForCurrentWord() the caller may have updated caches & sorting
        // Our navigation rule: when selecting key phrases (mode != .basic),
        // move to the next word among entries whose mapped_rootpart matches the current one,
        // ordered by ascending wordno.
        if mode != .basic, !currentPart.isEmpty, currentWn != Int.max {
            // 같은 mapped_rootpart 값끼리 묶고, 그 안에서 wordno 오름차순으로 이동
            let pool = entries
                .filter { normalizedRootPart($0) == currentPart && wordnoValue($0) != Int.max }
            // 같은 mapped_rootpart 풀에서 정렬
                .sorted { a, b in
                    let wa = wordnoValue(a), wb = wordnoValue(b)
                    if wa != wb { return wa < wb }
                    return a.word < b.word   // 동점 안정화
                }

            if !pool.isEmpty {
                var target: RootEntry? = nil
                if let next = pool.first(where: { wordnoValue($0) > currentWn }) {
                    target = next
                } else {
                    target = pool.first
                }
                // 단 하나뿐이고 그게 현재 단어면 폴백으로 내려가게 두기
                if let t = target, !(pool.count == 1 && t.word == current.word) {
                    recomputeSorted()
                    let afterList = sortedCache
                    if let idx = afterList.firstIndex(where: { $0.word == t.word }) {
                        withTransaction(txn) {
                            currentWordIndex = idx
                            resetToFirstMeaning()
                        }
                        CATransaction.flush()
                        return
                    }
                }
            }
        }
        // Fallback: previous generic ordering (keep the old behavior)
        let beforeList = sortedCache
        guard !beforeList.isEmpty, currentWordIndex >= 0, currentWordIndex < beforeList.count else { return }
        let beforeIndex = currentWordIndex

        func entryKey(_ e: RootEntry) -> String {
            let wn = wordnoValue(e)
            return (wn == Int.max) ? "x|\(e.word)" : "\(wn)|\(e.word)"
        }
        let beforeKey = entryKey(beforeList[beforeIndex])

        // afterList is the cache state post recomputation
        recomputeSorted()
        let afterList = sortedCache
        let sameSlotChanged = (beforeIndex < afterList.count) && (entryKey(afterList[beforeIndex]) != beforeKey)

        withTransaction(txn) {
            if sameSlotChanged {
                // Keep index if a new unstudied item moved into the same slot
            } else {
                if beforeIndex + 1 < afterList.count {
                    currentWordIndex = beforeIndex + 1
                } else {
                    currentWordIndex = min(beforeIndex, max(0, afterList.count - 1))
                }
            }
            resetToFirstMeaning()
        }
        CATransaction.flush()
    }
    
    private func moveToPreviousWord() {
        guard currentWordIndex > 0 else { return }
        currentWordIndex -= 1
        resetToFirstMeaning()
    }
    
    /// 현재 단어의 첫 의미로 리셋(없으면 1)
    private func resetToFirstMeaning() {
        if let entry = currentEntry {
            currentMeaningIndex = entry.wordMeans.first?.index ?? 1
        } else {
            currentMeaningIndex = 1
        }
        refreshActivationStateForCurrent()
        resetSelection()
    }
    
    /// 선택/애니메이션 상태 초기화
    private func resetSelection() {
        selectedKeyPhrase = nil
        // 기본값을 적용한 뒤, 현재 단어/의미에 저장된 선택값이 있으면 즉시 활성화로 전환
        refreshActivationStateForCurrent()
        animationStep = 0
        hideHeaderExample = false   // 상단 예시 줄 복구
    }

    /// 현재 단어/의미에 저장된 영·한 핵심문구가 모두 존재하면 즉시 활성화 상태로 전환
    private func refreshActivationStateForCurrent() {
        guard let entry = currentEntry else {
            showingSelection = (mode != StudyMode.basic)
            return
        }
        let eng = engDisplay(entry: entry, meaningIndex: currentMeaningIndex).trimmingCharacters(in: .whitespacesAndNewlines)
        let kor = korDisplay(entry: entry, meaningIndex: currentMeaningIndex).trimmingCharacters(in: .whitespacesAndNewlines)
        let hasEng = !eng.isEmpty
        let hasKor = !kor.isEmpty

        if mode != .basic {
            if hasEng && hasKor {
                // 둘 다 있으면: 기존대로 활성화(학습 완료로 간주)
                showingSelection = false
            } else {
                // 하나라도 없으면: 바로 활성화 + 학습 완료 처리
                showingSelection = false

                // 이미 완료 처리됐는지 보고 없으면 마킹
                let wn = wordnoValue(entry)
                if wn != Int.max {
                    if !completedWordnosCache.contains(wn) {
                        completedWordnosCache.insert(wn)
                        saveCompletedWordnos(completedWordnosCache)
                        recomputeSorted()
                    }
                } else {
                    if !completedWordsCache.contains(entry.word) {
                        completedWordsCache.insert(entry.word)
                        saveCompletedWords(completedWordsCache)
                        recomputeSorted()
                    }
                }
            }
        } else {
            // 기본 모드: 기존 규칙 유지
            showingSelection = (mode != StudyMode.basic)
        }
    }
    /// 이미 저장되어 있는 영/한 핵심구문(예: wordexamN_s/wordkexamN_s 또는 DB 예문)들을 기준으로
    /// 완료된 의미들을 meanings_completed에 동기화한다. (기존 데이터가 있을 때 다음 단어를 눌러도 반영되도록)
    private func syncCompletedMeaningsForCurrentEntry() {
        guard let entry = currentEntry,
              let idx = entries.firstIndex(where: { $0.word == entry.word }) else { return }
        let indices = entry.wordMeans.map { $0.index }
        for mi in indices {
            let e = engDisplay(entry: entry, meaningIndex: mi).trimmingCharacters(in: .whitespacesAndNewlines)
            let k = korDisplay(entry: entry, meaningIndex: mi).trimmingCharacters(in: .whitespacesAndNewlines)
            if !e.isEmpty, !k.isEmpty {
                // _dataManager.wrappedValue.markMeaningCompleted(entryIndex: idx, meaningIndex: mi)
            }
        }
    }
    /// 버튼 즉시 활성화 + 300ms 워치독 보장
    private func immediateActivate(within deadline: TimeInterval = 0.3) {
        // 새 트리거마다 토큰 증가 (이전 워치독 무효화)
        activationToken &+= 1
        let token = activationToken
        var txn = Transaction(); txn.disablesAnimations = true

        // 1) 즉시 비활성 플래그 해제 (애니메이션 없음)
        withTransaction(txn) { showingSelection = false }
        CATransaction.flush() // 가능한 즉시 커밋

        // 2) 다음 런루프 턴에서 한번 더 보정
        DispatchQueue.main.async {
            guard token == activationToken else { return }
            if showingSelection {
                withTransaction(txn) { showingSelection = false }
                CATransaction.flush()
            }
        }
        // 3) 최장 300ms 내에 최종 보정 (워치독)
        DispatchQueue.main.asyncAfter(deadline: .now() + deadline) {
            guard token == activationToken else { return }
            if showingSelection {
                withTransaction(txn) { showingSelection = false }
                CATransaction.flush()
            }
        }
    }
    
    /// 간단한 등장 애니메이션(0.5s 간격 두 번)
    private func startAnimation() {
        animationStep = 0
        for step in 1...2 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(step) * 0.5) {
                withAnimation(.easeInOut(duration: 0.4)) { animationStep = step }
            }
        }
    }
    
    /// 선택된 핵심 구문 저장(데이터 매니저로 반영)
    private func saveSelectedKeyPhrase(_ selected: (eng: String, kor: String)) {
        guard let idx = entries.firstIndex(where: { $0.word == currentEntry?.word }) else { return }
        _dataManager.wrappedValue.updateKeyPhrase(
            entryIndex: idx,
            meaningIndex: currentMeaningIndex,
            newEngPhrase: selected.eng,
            newKorPhrase: selected.kor
        )
        // ✅ 영/한이 모두 채워졌다면 현재 의미 index를 meanings_completed에 반영
        let engTrim = selected.eng.trimmingCharacters(in: .whitespacesAndNewlines)
        let korTrim = selected.kor.trimmingCharacters(in: .whitespacesAndNewlines)
        if !engTrim.isEmpty, !korTrim.isEmpty {
            // _dataManager.wrappedValue.markMeaningCompleted(entryIndex: idx, meaningIndex: currentMeaningIndex)
        }
    }
}

// MARK: - 텍스트 선택 박스(UIKit 브리지: 드래그/탭-범위 선택 모드)
// - systemDrag: 기본 드래그-선택(텍스트뷰)
// - tapRange: 두 번 탭하여 범위 선택(형광펜 효과)
struct TextSelectionBox: UIViewRepresentable {
    enum SelectionMode { case systemDrag, tapRange }

    let text: String
    let backgroundColor: Color
    let onSelectionChange: (String) -> Void
    var selectionMode: SelectionMode = .tapRange
    var highlightColor: Color = Color.yellow.opacity(0.35)
    // MARK: ⏱ 하이라이트 지연 시간 조정 포인트
    /// 두 번째 탭 이후 하이라이트 적용까지 대기 시간(초)
    /// - 0.0: 즉시 적용
    /// - 0.1~0.3: 빠르게(권장)
    /// - 1.0: 여유 있게(기본값)
    var secondTapHighlightDelay: TimeInterval = 0.0
    // MARK: ⚡️ 빠른 반응: 선택 확정 즉시(하이라이트 그리기 전에) 호출되는 경량 콜백
    // 이 콜백에서는 가벼운 UI 상태 전환만 처리하세요(예: 버튼 활성화).
    // 저장/디스크 IO 등 무거운 작업은 onSelectionChange에서 처리합니다.
    var onQuickSelect: ((String) -> Void)? = nil
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear

        let textView = UITextView()
        textView.isEditable = false
        textView.isSelectable = (selectionMode == .systemDrag)
        textView.font = UIFont.preferredFont(forTextStyle: .body) // 시스템 본문 크기
        textView.backgroundColor = UIColor(backgroundColor)       // 전달받은 배경색
        textView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8) // 내부 여백 8
        textView.tintColor = UIColor.systemBlue                   // 선택 핸들/커서 색
        textView.delegate = context.coordinator
        textView.layer.cornerRadius = 8
        textView.layer.borderWidth = 1
        textView.layer.borderColor = UIColor.systemBlue.withAlphaComponent(0.3).cgColor
        textView.layoutManager.allowsNonContiguousLayout = false // 전체 구간 하이라이트를 즉시 그리기 위해 contiguous 레이아웃 강제

        // Ensure predictable interaction & avoid stealing touches from nav bar
        textView.isScrollEnabled = true
        textView.isUserInteractionEnabled = true

        // 탭-범위 선택 제스처(모바일 친화)
        if selectionMode == .tapRange {
            let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
            // Don't swallow touches so navigation items (e.g., < 학습선택) still receive them
            tap.cancelsTouchesInView = false
            tap.delaysTouchesBegan = false
            tap.delaysTouchesEnded = false
            textView.addGestureRecognizer(tap)
        }

        // Render initial text (with possible highlight)
        context.coordinator.applyBaseOrHighlight(on: textView)

        textView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(textView)

        // 텍스트뷰를 컨테이너에 가득 채움(좌우/상하 0)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: container.topAnchor),
            textView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        if let textView = uiView.subviews.first as? UITextView {
            textView.backgroundColor = UIColor(backgroundColor) // 동적 배경 업데이트
            textView.isSelectable = (selectionMode == .systemDrag)

            if selectionMode == .tapRange {
                // 한글(NFD/NFC) false-diff 방지를 위해, 마지막 렌더된 NFC 캐시와 비교
                let incomingNFC = text.precomposedStringWithCanonicalMapping
                if context.coordinator.lastRenderedTextNFC != incomingNFC {
                    context.coordinator.firstTapIndex = nil
                    context.coordinator.highlightRange = nil
                    context.coordinator.applyBaseOrHighlight(on: textView)
                } else {
                    // no-op: 이미 textStorage에 반영됨 → 재빌드/재페인트 방지로 즉시 반응 유지
                }
            } else {
                // systemDrag 모드에서는 일반 텍스트 동기화
                let tv = textView.text ?? ""
                let lhs = tv.precomposedStringWithCanonicalMapping
                let rhs = text.precomposedStringWithCanonicalMapping
                if lhs != rhs {
                    textView.text = text
                    context.coordinator.lastRenderedTextNFC = rhs
                }
            }
        }
    }

    // 선택 이벤트를 약간 디바운스(0.15s)하여 과도한 콜백 방지
    class Coordinator: NSObject, UITextViewDelegate {
        var parent: TextSelectionBox
        var selectionTimer: Timer?
        var firstTapIndex: Int? = nil
        var highlightRange: NSRange? = nil
        // 마지막으로 렌더링한 원문(NFC 정규화) – 한글 조합형 비교 오류 방지용
        var lastRenderedTextNFC: String = ""
        init(_ parent: TextSelectionBox) { self.parent = parent }

        func applyBaseOrHighlight(on textView: UITextView) {
            let baseFont = textView.font ?? UIFont.preferredFont(forTextStyle: .body)
            let baseColor = textView.textColor ?? .label
            let baseAttrs: [NSAttributedString.Key: Any] = [
                .font: baseFont,
                .foregroundColor: baseColor
            ]
            let attr = NSMutableAttributedString(string: parent.text, attributes: baseAttrs)
            if let r = highlightRange {
                let full = (parent.text as NSString).length
                let safe = NSIntersectionRange(r, NSRange(location: 0, length: full))
                if safe.length > 0 {
                    let hlColor = UIColor(parent.highlightColor)
                    attr.addAttribute(.backgroundColor, value: hlColor, range: safe)
                }
            }
            // set attributed text (preserves highlight if present)
            textView.attributedText = attr
            // 업데이트된 텍스트를 캐시에 반영(NFC)
            lastRenderedTextNFC = parent.text.precomposedStringWithCanonicalMapping
        }

        // Fast-path: update only .backgroundColor attribute without rebuilding the whole attributed string.
        private func applyHighlightFast(on textView: UITextView) {
            let storage = textView.textStorage
            let len = storage.length
            guard len > 0 else {
                textView.attributedText = NSAttributedString(string: parent.text)
                return
            }
            UIView.performWithoutAnimation {
                storage.beginEditing()
                storage.removeAttribute(.backgroundColor, range: NSRange(location: 0, length: len))
                if let r = highlightRange, r.length > 0 {
                    let hlColor = UIColor(parent.highlightColor)
                    storage.addAttribute(.backgroundColor, value: hlColor, range: r)
                }
                storage.endEditing()
                // Force immediate invalidation/layout of the affected range
                let invalidateRange = (self.highlightRange ?? NSRange(location: 0, length: len))
                textView.layoutManager.invalidateDisplay(forCharacterRange: invalidateRange)
                let glyphRange = textView.layoutManager.glyphRange(forCharacterRange: invalidateRange, actualCharacterRange: nil)
                textView.layoutManager.ensureGlyphs(forGlyphRange: glyphRange)
                textView.layoutManager.ensureLayout(forGlyphRange: glyphRange)
                textView.setNeedsLayout()
                textView.layoutIfNeeded()
            }
        }

        // Full rebuild path: rebuild attributed string and assign to textView immediately (helps immediate paint on multiline/Hangul)
        private func applyHighlightImmediate(on textView: UITextView) {
            let baseFont = textView.font ?? UIFont.preferredFont(forTextStyle: .body)
            let baseColor = textView.textColor ?? .label
            let baseAttrs: [NSAttributedString.Key: Any] = [
                .font: baseFont,
                .foregroundColor: baseColor
            ]
            let attr = NSMutableAttributedString(string: parent.text, attributes: baseAttrs)
            if let r = highlightRange, r.length > 0 {
                let hlColor = UIColor(parent.highlightColor)
                let full = (parent.text as NSString).length
                let safe = NSIntersectionRange(r, NSRange(location: 0, length: full))
                if safe.length > 0 {
                    attr.addAttribute(.backgroundColor, value: hlColor, range: safe)
                }
            }
            UIView.performWithoutAnimation {
                textView.attributedText = attr
                // 강제 무효화 및 즉시 레이아웃/페인트 (멀티라인/조합문자 즉시 반응)
                let len = attr.length
                let fullRange = NSRange(location: 0, length: len)
                textView.layoutManager.invalidateDisplay(forCharacterRange: fullRange)
                let glyphRange = textView.layoutManager.glyphRange(forCharacterRange: fullRange, actualCharacterRange: nil)
                textView.layoutManager.ensureGlyphs(forGlyphRange: glyphRange)
                textView.layoutManager.ensureLayout(forGlyphRange: glyphRange)
                textView.setNeedsLayout()
                textView.layoutIfNeeded()
                textView.setNeedsDisplay()
                textView.layer.setNeedsDisplay()
                CATransaction.flush() // ← 이 프레임에서 바로 그리기 강제
            }
            // Cache rendered NFC to prevent unnecessary rebuilds on updateUIView
            lastRenderedTextNFC = parent.text.precomposedStringWithCanonicalMapping
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            // 드래그-선택 모드에서만 콜백 처리
            guard parent.selectionMode == .systemDrag else { return }

            // 기존 타이머 취소
            selectionTimer?.invalidate()

            let range = textView.selectedRange
            if range.length > 0, let ns = textView.text as NSString? {
                let selected = ns.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !selected.isEmpty else { return }

                // ⚡ 즉시 반응 경로: 반대편이 이미 선택되어 있다면 버튼을 곧바로 활성화
                // (무거운 저장/동기화는 뒤로 미룸)
                self.parent.onQuickSelect?(selected)

                // 💾 무거운 콜백은 짧게 디바운스하여 다음 프레임 이후에 실행
                self.selectionTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: false) { [weak self] _ in
                    self?.parent.onSelectionChange(selected)
                }
            }
        }

        // 탭-시작 → 탭-끝: 구간 하이라이트 & 선택 문자열 콜백
        // NOTE: We deliberately dispatch the selection callback to the next runloop turn
        // to ensure the highlight is painted immediately even if the callback triggers
        // expensive work (e.g., persistence) on the main thread.
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard parent.selectionMode == .tapRange,
                  let textView = gesture.view as? UITextView else { return }

            let point = gesture.location(in: textView)
            guard let idx = characterIndex(at: point, in: textView) else { return }

            if let start = firstTapIndex {
                // 두 번째 탭 → 범위 확정 + 형광펜 배경 (지연 시간 = parent.secondTapHighlightDelay)
                let lo = min(start, idx)
                let hi = max(start, idx)
                let length = max(1, hi - lo + 1)
                let candidate = NSRange(location: lo, length: length)
                let fullLen = textView.textStorage.length
                let safe = NSIntersectionRange(candidate, NSRange(location: 0, length: fullLen))
                guard safe.length > 0 else {
                    firstTapIndex = nil
                    highlightRange = nil
                    applyHighlightFast(on: textView)
                    return
                }

                firstTapIndex = nil

                // [REPLACEMENT] 즉시 하이라이트 & 즉시 버튼 활성화 (경량 경로), 무거운 콜백은 지연
                let appliedRange = safe
                let delay = parent.secondTapHighlightDelay

                // 즉시 하이라이트 & 즉시 버튼 활성화 (경량 경로)
                if let ns = self.parent.text as NSString? {
                    let selected = ns.substring(with: appliedRange).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !selected.isEmpty else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()

                // 1) 하이라이트를 먼저 즉시 적용 (지연 없음) — 즉시 페인트 보장
                self.highlightRange = appliedRange
                self.applyHighlightImmediate(on: textView)
                CATransaction.flush()

                // 2) 경량 콜백(버튼 활성화)은 즉시 호출 — 하이라이트는 이미 적용됨
                self.parent.onQuickSelect?(selected)

                    // 3) 무거운 콜백(onSelectionChange)은 다음 런루프 또는 지연으로 이동
                    let selectionToSend = selected
                    if delay <= 0 {
                        DispatchQueue.main.async {
                            self.parent.onSelectionChange(selectionToSend)
                        }
                    } else {
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            self.parent.onSelectionChange(selectionToSend)
                        }
                    }
                }
            } else {
                // 첫 번째 탭 → 시작점 기억 + 시작 위치 1글자 하이라이트(형광펜 시작점 표시)
                let maxIndex = max(0, textView.textStorage.length - 1)
                let clamped = min(idx, maxIndex)
                firstTapIndex = clamped
                highlightRange = NSRange(location: clamped, length: 1)
                applyHighlightFast(on: textView)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }

        private func characterIndex(at point: CGPoint, in textView: UITextView) -> Int? {
            var location = point
            // view 좌표 → text container 좌표로 보정(인셋/스크롤 반영)
            location.x -= textView.textContainerInset.left
            location.y -= textView.textContainerInset.top
            location.x += textView.contentOffset.x
            location.y += textView.contentOffset.y

            let layoutManager = textView.layoutManager
            let container = textView.textContainer
            let idx = layoutManager.characterIndex(for: location, in: container, fractionOfDistanceBetweenInsertionPoints: nil)
            return (idx < textView.textStorage.length) ? idx : nil
        }

        deinit { selectionTimer?.invalidate() }
    }
}



// MARK: - 서브뷰 분리: 메인 단어 배너
private struct MainWordBannerView: View {
    let animationsEnabled: Bool
    let entry: RootEntry
    let currentMeaningIndex: Int
    @Binding var showExperimental: Bool   // 상단 "기본!!!" 버튼과 StudyMain에서 전달되는 실험 애니메이션 표시 여부 (Binding)
    @Binding var hideHeaderExample: Bool  // Step C에서 상단 예시 줄 숨김 제어
    // Step D: 최종 단계에서 메인 배너의 "단어뜻"(WordMeanX)을 노출하기 위한 바인딩
    @State private var revealMeaning: Bool = false
    var onAppear: (() -> Void)? = nil

    // 로컬 헬퍼: 현재 의미 문자열
    private func currentMeaning() -> String? {
        entry.wordMeans.first { $0.index == currentMeaningIndex }?.meaning
    }

    // 로컬 헬퍼: 단어 조각 + 아래 미니 라벨
    @ViewBuilder
    private func wordFragment(text: String, subLabel: String?, isHighlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(.system(size: 48, weight: isHighlighted ? .bold : .heavy))
                .foregroundStyle(isHighlighted ? .blue : .primary)
                .multilineTextAlignment(.leading)
                .transition(.opacity)
            if let sub = subLabel, !sub.isEmpty {
                Text(sub)
                    .font(.system(size: 14))            // ← 서브 뜻 폰트 크기 (예: 14pt). 더 키우려면 15~17로, 줄이려면 12~13.
                    // .font(.footnote)                 // (대안) 시스템 프리셋 사용 시: footnote(≈13), callout(≈16)
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { // 배너 내부 줄 간격 (단어/아래줄)
            // 1) 단어(조각) 표시: 각 조각을 VStack으로 묶어 "큰 글자 + 바로 아래 작은 뜻" 구조로 만듦
            //    - 매칭된 조각은 파란색 + Bold로 강조 (isHighlighted)
            //    - 조각 아래의 "작은 뜻" 라벨은 캡션 톤으로 고정폭 표시(줄바꿈 방지)
            // ───────────────────────────────────────────────────────────────
            // (요청) 상단의 정적 'advent' 및 'to/come -> 요약' 표시는 제거
            EmptyView()

            // 항상 보여 주기 위해 worddivM가 없을 때는 빈 문자열 사용
            let finalKeyword = entry.getWorddivM(for: currentMeaningIndex) ?? ""

            // 왼쪽/오른쪽/접미 칩 텍스트 및 미니 라벨 추출 로직 (최대 3조각 지원)
            let divs = entry.wordDivs
            let rootIdx = divs.firstIndex(where: { $0.f == entry.matched_worddiv_f }) ?? 0

            let labelForIdx: (Int) -> String? = { idx in
                switch idx {
                case 0: return (entry.worddiv1_m?.isEmpty == false) ? entry.worddiv1_m : nil
                case 1: return (entry.worddiv2_m?.isEmpty == false) ? entry.worddiv2_m : nil
                case 2: return (entry.worddiv3_m?.isEmpty == false) ? entry.worddiv3_m : nil
                default: return nil
                }
            }

            let leftIdx: Int? = (rootIdx > 0) ? (rootIdx - 1) : nil
            let tailIdx: Int? = (rootIdx + 1 < divs.count) ? (rootIdx + 1) : nil

            let leftText = leftIdx != nil ? divs[leftIdx!].f : ""
            let leftSub  = leftIdx != nil ? labelForIdx(leftIdx!) : nil
            let rightText = divs.isEmpty ? entry.word : divs[rootIdx].f
            let rightSub  = labelForIdx(rootIdx)
            let tailText  = tailIdx != nil ? divs[tailIdx!].f : nil
            let tailSub   = tailIdx != nil ? labelForIdx(tailIdx!) : nil

            RootComposeAnimationView(
                leftText: leftText,
                leftSub: leftSub,
                rightText: rightText,
                rightSub: rightSub,
                tailText: tailText,
                tailSub: tailSub,
                finalSummary: finalKeyword,
                hideHeaderExample: $hideHeaderExample,
                revealMeaning: $revealMeaning,
                mainMeaning: currentMeaning(),
                animationsEnabled: animationsEnabled   // ✅ 추가
            )
            .id("compose-\(entry.word)-\(currentMeaningIndex)")
            .padding(.horizontal)
            .padding(.top, 4)
            // ───────────────────────────────────────────────────────────────
            // 2) 현재 의미 본문: 스샷에서 하단에 보조 텍스트가 따라오는 느낌
            //    - 본문은 회색(secondary) 톤, callout 사이즈로 가독성 확보
            // ───────────────────────────────────────────────────────────────

        }
        .padding(.vertical, 20)   // 배너 상하 여백: 독립 섹션 느낌
        .onAppear {
            revealMeaning = false
            // StudyMain에서 "기본" 모드로 진입 시, 실험 애니메이션을 자동 실행
            let shouldStart = UserDefaults.standard.bool(forKey: "StartExperimentalAnimation")
            if shouldStart {
                // 다음 화면 진입 시 1회만 켜지도록, 값을 즉시 제거
                UserDefaults.standard.removeObject(forKey: "StartExperimentalAnimation")
                // 헤더의 "기본!!!" 버튼과 동일한 효과 (Binding으로 상태 토글)
                showExperimental = true
            }
            onAppear?()
        }
    }
}

/*
 MARK: - 형태소 조립 애니메이션 (실험)
 진행 순서(왼쪽→오른쪽):
 A-1) 왼쪽 작은 뜻: worddiv1_m (예: "to")
 A-2) 오른쪽 작은 뜻: worddiv2_m (예: "come")
 B)   요약(군집 키워드): worddivM1 / WordDivM1 (예: "옴, 도착") → 화살표와 함께 표시
 D)   X (예: Wo단어의 뜻(메인 배너): WordMeanrdMean1) — 굵은 화살표와 함께 원래 자리에서 노출

 참고 필드:
 - 매칭 어근: matched_worddiv_f (예: "vent")
 - 루트 예시: mapped_rootexam : mapped_rootkexam (예: "prevent : 미리 나와 준비하다 막다; 예방하다")
 */
private struct RootComposeAnimationView: View {
    // 사용자 지정 표기: "-> 옴 , 도착" 처럼 쉼표 앞에 공백을 삽입
    private var formattedSummary: String {
        let s = finalSummary
            .replacingOccurrences(of: ",", with: " , ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        return s
    }


    @State private var typingIndex: Int = 0
    @State private var typingTimer: Timer? = nil
    // 좌/우/접미 칩 텍스트와 미니 라벨
    let leftText: String
    let leftSub: String?
    let rightText: String
    let rightSub: String?
    let tailText: String?
    let tailSub: String?

    // 최종 요약(예: "옴, 도착")
    let finalSummary: String
    // Step C(요약이 청록으로 바뀌는 순간)에 상단 예시 줄을 숨기기 위한 바인딩
    @Binding var hideHeaderExample: Bool
    // Step D: 최종 단계에서 메인 배너의 "단어뜻"(WordMeanX)을 노출하기 위한 바인딩
    @Binding var revealMeaning: Bool
    // 메인 배너에 실제로 노출될 단어 뜻(WordMeanX) – Step D 중복 방지용 비교에 사용
    let mainMeaning: String?
    let animationsEnabled: Bool

    @State private var showA = false
    @State private var showB = false
    @State private var showC = false
    @State private var showSubL = false
    @State private var showSubR = false
  

    // Step B(요약)와 Step D(메인 뜻)가 사실상 같은 내용일 때, 중복 노출 방지
    private var isSummaryDuplicated: Bool {
        guard let m = mainMeaning else { return false }
        func norm(_ s: String) -> String {
            return s
                .lowercased()
                .replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: "·", with: "")
                .replacingOccurrences(of: "，", with: "")
        }
        let a = norm(m)
        let b = norm(finalSummary)
        return a == b || a.contains(b) || b.contains(a)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 단어 조각(접두/어근/접미)은 항상 **한 줄**에 배치
            // 요약(→ …)은 항상 다음 줄에 배치하여 단어 조각 줄의 줄바꿈을 방지
            HStack(alignment: .top, spacing: 0) {
                // 좌측 칩(접두사 등)
                VStack(alignment: .center, spacing: 2) {
                    Text(leftText)
                        .font(.system(size: 48, weight: .heavy))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)   // 한 줄 유지를 위해 필요 시 축소
                        .allowsTightening(true)
                        .layoutPriority(1)
                        .multilineTextAlignment(.leading)
                    if let s = leftSub, !s.isEmpty {
                        Text(s)
                            .font(.system(size: 17))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .opacity(showSubL ? 1 : 0)
                            .animation(.easeInOut(duration: 0.2), value: showSubL)
                    }
                }
                .opacity(showA ? 1 : 0)
                .animation(.easeInOut(duration: durationA), value: showA)

                // 어근 칩(매칭)
                VStack(alignment: .center, spacing: 2) {
                    Text(rightText)
                        .font(.system(size: 48, weight: .bold))
                        .foregroundStyle(.blue)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .allowsTightening(true)
                        .layoutPriority(1)
                        .multilineTextAlignment(.leading)
                    if let s = rightSub, !s.isEmpty {
                        Text(s)
                            .font(.system(size: 17))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .opacity(showSubR ? 1 : 0)
                            .animation(.easeInOut(duration: 0.2), value: showSubR)
                    }
                }
                .opacity(showA ? 1 : 0)
                .animation(.easeInOut(duration: durationA), value: showA)

                // (옵션) 접미 칩
                if let t = tailText, !t.isEmpty {
                    VStack(alignment: .center, spacing: 2) {
                        Text(t)
                            .font(.system(size: 48, weight: .heavy))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .allowsTightening(true)
                            .layoutPriority(1)
                            .multilineTextAlignment(.leading)
                        if let s = tailSub, !s.isEmpty {
                            Text(s)
                                .font(.system(size: 17))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .opacity(showSubR ? 1 : 0)
                                .animation(.easeInOut(duration: 0.2), value: showSubR)
                        }
                    }
                    .opacity(showA ? 1 : 0)
                    .animation(.easeInOut(duration: durationA), value: showA)
                }

            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .top)

            // NEW (moved): Step B summary line directly under the small sublabels
            HStack(spacing: 6) {
                // 화살표는 항상 표시(애니메이션 없음)
                Text("→")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                // 요약 텍스트는 showB 시에만 타이핑 등장하지만, 항상 자리를 고정하기 위해 플레이스홀더 유지
                if animationsEnabled {
                    ZStack(alignment: .leading) {
                        Text(formattedSummary)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .hidden()
                        if showB {
                            Text(String(formattedSummary.prefix(typingIndex)))
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .onAppear { startTyping() }
                                .onDisappear { stopTyping() }
                        }
                    }
                } else {
                    Text(formattedSummary)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.top, 6)
            .frame(height: 24)

            // Meaning line (wordMean2) - fixed height, reserved space
            HStack(spacing: 6) {
                // 화살표는 항상 표시(애니메이션 없음)
                Text("→")
                    .font(.headline)
                    .fontWeight(.heavy)
                    .foregroundStyle(.teal)
                // 의미 텍스트는 나중에만 노출하되, 자리 고정용 플레이스홀더 유지
                ZStack(alignment: .leading) {
                    if revealMeaning, let m = mainMeaning, !m.isEmpty {
                        Text(m)
                            .font(.callout)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    } else {
                        Text(" ")
                            .font(.callout)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                            .hidden()
                    }
                }
            }
            .frame(height: 26)
        }
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .top)
        .onAppear {
            if animationsEnabled {
                play()
            } else {
                // 애니메이션 없이 즉시 노출
                hideHeaderExample = false
                revealMeaning = true
                showA = true
                showB = true
                showC = true
                showSubL = true
                showSubR = true
                typingIndex = formattedSummary.count
            }
        }

    }

    // 접근성: Reduce Motion 켜지면 시간을 단축하고 offset 효과를 최소화
    private var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }
private var durationA: Double { reduceMotion ? 0.06 : 0.16 } // Step A (faster)
private var durationB: Double { reduceMotion ? 0.08 : 0.20 } // Step B (faster)
private var durationC: Double { reduceMotion ? 0.08 : 0.18 } // Step C (faster)

    private func startTyping() {
        stopTyping()
        typingIndex = 0
        let targetCount = formattedSummary.count
        guard targetCount > 0 else { return }
        let interval = UIAccessibility.isReduceMotionEnabled ? 0.015 : 0.02
        typingTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { timer in
            if typingIndex < targetCount {
                typingIndex += 1
            } else {
                timer.invalidate()
                typingTimer = nil
            }
        }
    }

    private func stopTyping() {
        typingTimer?.invalidate()
        typingTimer = nil
    }

    private func play() {
        // 초기화: 상단 예시 줄 보이도록 + 배너 의미는 숨긴 상태에서 시작
        hideHeaderExample = false
        revealMeaning = false

        // Step A: 좌/우 칩 본문 페이드 인 (동시 또는 약한 격차)
        withAnimation(.easeInOut(duration: durationA)) {
            showA = true
        }
        // Step A-1: 왼쪽 작은 뜻(예: worddiv1_m = "to")
        DispatchQueue.main.asyncAfter(deadline: .now() + durationA) {
            withAnimation(.easeInOut(duration: 0.20)) {
                showSubL = true
            }
            // Step A-2: 오른쪽 작은 뜻(예: worddiv2_m = "come")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                withAnimation(.easeInOut(duration: 0.20)) {
                    showSubR = true
                }
                // Step B: 요약(예: worddivM1 = "옴, 도착") 등장 (→ 옴, 도착)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    withAnimation(.easeInOut(duration: durationB)) {
                        showB = true
                    }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    // Step D: 마지막으로 메인 배너의 '단어뜻'(WordMeanX) 노출
                    DispatchQueue.main.asyncAfter(deadline: .now() + durationB) {
                        withAnimation(.easeInOut(duration: durationC)) {
                            revealMeaning = true
                            showC = true
                        }
                    }
                }
            }
        }
    }
}

