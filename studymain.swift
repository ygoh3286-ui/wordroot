import SwiftUI
import QuartzCore
// [변경] StudyViewPoint 이니셜라이저가 (title:dataManager:entries:) 형태로 고정되어 있어 모든 호출부에 dataManager를 명시적으로 전달합니다.
//        dataManager 변수명은 파일 내 선언(@ObservedObject var dataManager: WordDataManager 등)이나 WordDataManager.shared를 사용하도록 처리했습니다.

// MARK: - 로더 (파일명 대소문자 무관)
enum DBLoader {
    // 가능한 파일명들 (대소문자 조합)
    private static let possibleFileNames = [
        "db_root",      // 소문자
        "DB_root",      // 첫글자 대문자
        "DB_ROOT",      // 모두 대문자
        "Db_Root"     // 단어별 첫글자 대문자

    
    ]
    
    static func loadAll() -> [RootEntry] {
        // 여러 파일명 시도
        for fileName in possibleFileNames {
            if let url = Bundle.main.url(forResource: fileName, withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let arr = try? JSONDecoder().decode([RootEntry].self, from: data) {
                
                print("✅ DB 파일 로드 성공: \(fileName).json, count = \(arr.count)")
                
                // 정렬: 1) mapped_rootpart 번호 오름차순(nil은 뒤로)  2) word 알파벳 순
                return arr.sorted { lhs, rhs in
                    let lx = lhs.codeNumber ?? Int.max
                    let rx = rhs.codeNumber ?? Int.max
                    if lx != rx { return lx < rx }
                    return lhs.word < rhs.word
                }
            }
        }
        
        print("❌ DB 파일을 찾을 수 없습니다. 시도한 파일명들:")
        for fileName in possibleFileNames {
            print("   - \(fileName).json")
        }
        
        return []
    }
}

// MARK: - 그룹 정의
enum StudyGroup: String, CaseIterable, Identifiable {
    case record = "기록"
    case value  = "가치"
    case action = "행동"
    case change = "변화"

    var id: String { rawValue }

    var codes: Set<String> {
        switch self {
        case .record: return ["01", "02", "03", "07"]
        case .value:  return ["11", "12", "06"]
        case .action: return ["08", "09", "10"]
        case .change: return ["04", "05", "13"]
        }
    }

    var color: Color {
        switch self {
        case .record: return .orange
        case .value:  return .purple
        case .action: return .blue
        case .change: return .green
        }
    }
}

// MARK: - 학습 모드
enum StudyMode: String, CaseIterable, Identifiable {
    case interactive = "핵심구문 선택"
    case basic = "기본형"
    case rootBased = "어근 중심 형"
    
    var id: String { rawValue }
    
    var description: String {
        switch self {
        case .interactive: return "능동적 학습: 핵심구문을 직접 선택"
        case .basic: return "수동적 학습: 기존 방식"
        case .rootBased: return "어근 중심: 어근별 정렬"
        }
    }
}

// MARK: - 학습 필터
enum StudyFilter: String, CaseIterable, Identifiable {
    case all = "전체"
    case unstudied = "미학습"
    case completed = "완료"
    
    var id: String { rawValue }
    
    var systemImage: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .unstudied: return "circle"
        case .completed: return "checkmark.circle.fill"
        }
    }
}

// MARK: - StudyMain View
struct StudyMain: View {
    @State private var allEntries: [RootEntry] = DBLoader.loadAll()
    @State private var selectedGroup: StudyGroup? = nil
    @State private var selectedMode: StudyMode = .basic
    @State private var selectedFilter: StudyFilter = .all
    @State private var navigateToStudy = false
    @State private var showResetSheet: Bool = false
    @EnvironmentObject var dataManager: WordDataManager

    // MARK: - Progress helpers (use WordDataManager.meaningsCompleted)
    private func entryIndex(inAllEntriesFor entry: RootEntry) -> Int? {
        return dataManager.entries.firstIndex { $0.word == entry.word }
    }

    private func completedMeaningCount(entryIndex: Int) -> Int {
        guard entryIndex >= 0 && entryIndex < dataManager.entries.count else { return 0 }
        return dataManager.entries[entryIndex].meanings_completed.count
    }

    private func isFullyStudied(entryIndex: Int) -> Bool {
        guard entryIndex >= 0 && entryIndex < dataManager.entries.count else { return false }
        let total = dataManager.entries[entryIndex].wordMeans.count
        guard total > 0 else { return false }
        return completedMeaningCount(entryIndex: entryIndex) >= total
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                // 상단 우측, 회색 박스 바깥의 소형 리셋 버튼
                // - 위치: 회색 카드 위쪽에 별도 배치(카드 외부)
                // - 정렬: 오른쪽 정렬(Spacer로 밀어 배치)
                // - 크기: 내부 패딩 가로 8pt, 세로 4pt / 캡슐 배경 systemGray5
                HStack {
                    Spacer()
                    Button(action: { showResetSheet = true }) {
                        HStack(spacing: 4) { // 아이콘-텍스트 간격 4pt
                            Image(systemName: "arrow.counterclockwise")
                                .font(.caption2) // ≈11pt
                            Text("리셋")
                                .font(.caption2) // ≈11pt, 작은 버튼에 맞춘 크기
                                .fontWeight(.medium)
                        }
                        .padding(.horizontal, 8) // 좌우 8pt
                        .padding(.vertical, 4)   // 상하 4pt
                        .foregroundStyle(.secondary) // 무난한 중립 색상
                        .background(Color(UIColor.systemGray5)) // 캡슐 배경: 연한 회색
                        .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal) // 좌우 16pt(기본)
                .padding(.bottom, 4)  // 아래 여백 4pt (카드와의 간격)

                // 전체 진도 카드 (축소)
                compactProgressCard
                    .padding(.horizontal)

                // 학습 그룹 선택 섹션 (축소)
                VStack(spacing: 12) {  // spacing 감소 20 → 12
                    Text("학습 그룹 선택")
                        .font(.headline)  // title2 → headline
                        .fontWeight(.semibold)

                    // 4개 그룹을 2x2 그리드로 배치
                    let columns = [GridItem(.flexible()), GridItem(.flexible())]
                    LazyVGrid(columns: columns, spacing: 12) {  // spacing 감소 16 → 12
                        ForEach(StudyGroup.allCases) { group in
                            compactGroupCard(group)
                        }
                    }
                }
                .padding(.horizontal)

                // 학습 모드 선택 섹션 (축소)
                VStack(spacing: 12) {  // spacing 감소 20 → 12
                    Text("학습 모드 선택")
                        .font(.headline)  // title2 → headline
                        .fontWeight(.semibold)

                    HStack(spacing: 8) {  // 가로로 배치
                        ForEach(StudyMode.allCases) { mode in
                            Button(action: {
                                selectedMode = mode
                            }) {
                                VStack(spacing: 4) {
                                    Image(systemName: selectedMode == mode ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(selectedMode == mode ? .blue : .secondary)

                                    Text(mode.rawValue)
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundStyle(.primary)
                                    // 설명 문구 제거됨
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 4)
                                .background(
                                    selectedMode == mode ?
                                    Color.blue.opacity(0.1) :
                                    Color.clear
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    selectedMode == mode ?
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.blue, lineWidth: 1.5) :
                                    nil
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.vertical, 8)  // 상하 여백 추가

            // 고정 학습 시작 버튼
            VStack(spacing: 0) {
                Divider()

                Button(action: {
                    startStudy()
                }) {
                    HStack {
                        Image(systemName: "play.fill")
                            .font(.subheadline)

                        Text("학습 시작")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)  // padding 감소
                    .background(
                        selectedGroup != nil ?
                        Color.blue :
                        Color.gray
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .disabled(selectedGroup == nil)
                .padding(.horizontal)
                .padding(.vertical, 12)  // padding 감소
                .background(Color(UIColor.systemBackground))
            }
        }
        .navigationTitle("학습 선택")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $navigateToStudy) {
            studyDestination
        }
        .onAppear {
            checkDB()
            // dataManager의 데이터로 업데이트
            allEntries = dataManager.entries
        }
        .onReceive(dataManager.$entries) { updated in
            allEntries = updated
        }
        .onReceive(dataManager.objectWillChange) { _ in
            // Any mutation inside WordDataManager that calls objectWillChange will refresh this list
            allEntries = dataManager.entries
        }
        .onChange(of: navigateToStudy) { newValue in
            if newValue == false {
                // Returning from study screens: pull latest progress
                allEntries = dataManager.entries
            }
        }
        .sheet(isPresented: $showResetSheet) {
            ResetOptionsSheet(
                resetAllAction: { resetAllEntries() },
                resetStudiedAction: { resetStudiedEntries() },
                resetCheckedAction: { resetCheckedMeanings() }
            )
        }
    }
    
    // MARK: - UI 컴포넌트들 (축소 버전)
    
    // 축소된 전체 진도 카드 (WordDataManager 기준)
private var compactProgressCard: some View {
    let totalWords = dataManager.entries.count
    let completedWords = dataManager.entries.indices.filter { isFullyStudied(entryIndex: $0) }.count

    return VStack(spacing: 8) { // [간격] 카드 내부 수직 간격 8pt
        // ┌────────────────────────────────────────────────────────────┐
        // │  좌측: 제목(헤드라인 17pt)  ───────────  우측: 원형 % (44×44) │
        // │  두 요소를 같은 HStack에 배치하여 '세로 중앙선'을 일치시킴     │
        // └────────────────────────────────────────────────────────────┘
        HStack(alignment: .center, spacing: 8) { // [정렬] 수평 배치, 중앙 정렬, 요소 간격 8pt
            // [텍스트] "전체 학습 진도"
            // - 폰트: .headline(≈17pt)
            // - 두께: semibold
            // - 기준선: HStack의 수직 센터와 동일한 라인에 위치
            Text("전체 학습 진도")
                .font(.headline)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading) // [위치] 왼쪽 정렬, 남는 공간 확장

            // [원형 % 인디케이터]
            // - 크기: 44×44pt
            // - 스트로크 굵기: 5pt
            // - 정렬: HStack 우측에 배치되어 제목과 동일한 수평 라인(세로 중심) 맞춤
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 5)
                    .frame(width: 44, height: 44)
                Circle()
                    .trim(from: 0, to: totalWords > 0 ? Double(completedWords) / Double(totalWords) : 0)
                    .stroke(Color.green, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .frame(width: 44, height: 44)
                    .rotationEffect(.degrees(-90))
                Text("\(Int((Double(completedWords) / Double(max(totalWords, 1))) * 100))%")
                    .font(.caption) // ≈12–13pt
                    .fontWeight(.bold)
            }
        }
    }
    .padding(12) // [여백] 카드 안쪽 패딩: 상하좌우 12pt
    .background(Color(UIColor.systemGray6)) // [배경] 시스템 그레이 6 (라이트/다크 자동 대응)
    .clipShape(RoundedRectangle(cornerRadius: 10)) // [모서리] 10pt 라운딩
}

    
    // 축소된 그룹 카드 (진도: meaningsCompleted 기준)
    private func compactGroupCard(_ group: StudyGroup) -> some View {
        let groupEntries = filtered(for: group)
        let completedCount: Int = groupEntries.reduce(0) { acc, entry in
            if let idx = entryIndex(inAllEntriesFor: entry), isFullyStudied(entryIndex: idx) { return acc + 1 }
            return acc
        }
        let totalCount = groupEntries.count

        return Button(action: {
            selectedGroup = group
        }) {
            VStack(spacing: 6) {
                HStack {
                    Text(group.rawValue)
                        .font(.subheadline)
                        .fontWeight(.bold)

                    Spacer()

                    Text("\(completedCount)/\(totalCount)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }


                // 진도 바
                ProgressView(value: Double(completedCount), total: Double(totalCount))
                    .progressViewStyle(LinearProgressViewStyle(tint: group.color))
                    .frame(height: 3)


            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 70)
            .background(
                selectedGroup == group ?
                group.color.opacity(0.3) :
                group.color.opacity(0.12)
            )
            .overlay(
                selectedGroup == group ?
                RoundedRectangle(cornerRadius: 10)
                    .stroke(group.color, lineWidth: 2) :
                nil
            )
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var overallProgressCard: some View {
        let totalWords = dataManager.entries.count
        let completedWords = dataManager.entries.indices.filter { isFullyStudied(entryIndex: $0) }.count
        let inProgressWords = dataManager.entries.indices.filter { completedMeaningCount(entryIndex: $0) > 0 && !isFullyStudied(entryIndex: $0) }.count
        let unstudiedWords = totalWords - completedWords - inProgressWords

        return VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("총 \(totalWords)개 단어")
                        .font(.headline)
                        .fontWeight(.bold)

                    Text("완료 \(completedWords) · 진행 \(inProgressWords) · 미학습 \(unstudiedWords)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // 원형 진도 표시
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.3), lineWidth: 6)
                        .frame(width: 50, height: 50)

                    Circle()
                        .trim(from: 0, to: totalWords > 0 ? Double(completedWords) / Double(totalWords) : 0)
                        .stroke(Color.green, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: 50, height: 50)
                        .rotationEffect(.degrees(-90))

                    Text("\(Int((Double(completedWords) / Double(totalWords > 0 ? totalWords : 1)) * 100))%")
                        .font(.caption2)
                        .fontWeight(.bold)
                }
            }

            // 진도 바
            ProgressView(value: Double(completedWords), total: Double(totalWords))
                .progressViewStyle(LinearProgressViewStyle(tint: .green))
                .frame(height: 8)
        }
        .padding()
        .background(Color(UIColor.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    // 필터 선택 섹션
    private var filterSelectionSection: some View {
        return VStack(spacing: 16) {
            Text("학습 상태 필터")
                .font(.headline)
                .fontWeight(.semibold)
            
            HStack(spacing: 12) {
                ForEach(StudyFilter.allCases) { filter in
                    Button(action: {
                        selectedFilter = filter
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: filter.systemImage)
                                .font(.caption)
                            
                            Text(filter.rawValue)
                                .font(.caption)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            selectedFilter == filter ?
                            Color.blue : Color.clear
                        )
                        .foregroundStyle(
                            selectedFilter == filter ?
                            .white : .primary
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
        .padding(.horizontal)
    }
    
    // 그룹별 진도 카드
    private func groupCardWithProgress(_ group: StudyGroup) -> some View {
        let groupEntries = filtered(for: group)
        let filteredEntries = applyFilter(to: groupEntries)
        let completedCount = groupEntries.filter { $0.isFullyStudied }.count
        let totalCount = groupEntries.count
        
        return Button(action: {
            selectedGroup = group
        }) {
            VStack(spacing: 8) {
                HStack {
                    Text(group.rawValue)
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Spacer()
                    
                    Text("\(completedCount)/\(totalCount)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                
                Text(group.codes.sorted().joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                // 진도 바
                ProgressView(value: Double(completedCount), total: Double(totalCount))
                    .progressViewStyle(LinearProgressViewStyle(tint: group.color))
                    .frame(height: 4)
                
                // 필터 결과 표시(필터가 활성일 때만)
                if selectedFilter != .all && filteredEntries.count != totalCount {
                    let label = (selectedFilter == .completed) ? "완료" : "미학습"
                    Text("\(label) \(filteredEntries.count)개")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(
                selectedGroup == group ?
                group.color.opacity(0.3) :
                group.color.opacity(0.12)
            )
            .overlay(
                selectedGroup == group ?
                RoundedRectangle(cornerRadius: 14)
                    .stroke(group.color, lineWidth: 3) :
                nil
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - 뷰퍼 함수들
    
    @ViewBuilder
    private var studyDestination: some View {
        if let selectedGroup = selectedGroup {
            let entries = filtered(for: selectedGroup)
            let title = "어근 학습 · \(selectedGroup.rawValue)"
            
            switch selectedMode {
            case .interactive:
                StudyViewPoint(
                    title: title,
                    dataManager: dataManager,
                    entries: entries,
                    mode: .interactive
                )
            case .basic:
                StudyViewPoint(
                    title: title,
                    dataManager: dataManager,
                    entries: entries,
                    mode: .basic
                )
            case .rootBased:
                StudyViewRoot(
                    title: title,
                    entries: entries,
                    allowedCodes: selectedGroup.codes
                )
            }
        } else {
            EmptyView()
        }
    }
    
    private func filtered(for group: StudyGroup) -> [RootEntry] {
        let wanted = group.codes
        return dataManager.entries.filter { entry in
            guard let code = entry.codeTwoDigit else { return false }
            return wanted.contains(code)
        }
    }
    
    // 필터 적용 함수 (meaningsCompleted 기준)
    private func applyFilter(to entries: [RootEntry]) -> [RootEntry] {
        switch selectedFilter {
        case .all:
            return entries
        case .unstudied:
            return entries.filter { entry in
                if let idx = entryIndex(inAllEntriesFor: entry) {
                    return completedMeaningCount(entryIndex: idx) == 0
                }
                return true
            }
        case .completed:
            return entries.filter { entry in
                if let idx = entryIndex(inAllEntriesFor: entry) {
                    return isFullyStudied(entryIndex: idx)
                }
                return false
            }
        }
    }

    // 학습 리셋 함수
private func resetProgressForSelected() {
    // 엔트리별로 미학습 상태로 초기화
    for i in allEntries.indices {
        let entry = allEntries[i]
        let shouldReset: Bool = {
            switch selectedFilter {
            case .all: return true
            case .completed: return entry.isFullyStudied
            default: return false
            }
        }()
        if shouldReset {
            // 의미 완료 목록/횟수/날짜를 초기화 (필드가 존재할 경우)
            allEntries[i].meanings_completed.removeAll()
            if allEntries[i].study_count > 0 { allEntries[i].study_count = 0 }
            allEntries[i].last_studied_date = nil
        }
    }
}
private func resetAllEntries() {
    // Reset on the single source of truth: dataManager
    for i in dataManager.entries.indices {
        // Clear per-entry persisted fields
        dataManager.entries[i].meanings_completed.removeAll()
        if dataManager.entries[i].study_count > 0 { dataManager.entries[i].study_count = 0 }
        dataManager.entries[i].last_studied_date = nil
        // Do not clear in-memory progress map here
    }
    // Publish and mirror into local snapshot used by this view
    dataManager.objectWillChange.send()
    allEntries = dataManager.entries
}

private func resetStudiedEntries() {
    for i in dataManager.entries.indices {
        let hasProgress = !(dataManager.entries[i].meanings_completed.isEmpty) || dataManager.entries[i].study_count > 0 || (dataManager.entries[i].last_studied_date != nil)
        if hasProgress {
            dataManager.entries[i].meanings_completed.removeAll()
            if dataManager.entries[i].study_count > 0 { dataManager.entries[i].study_count = 0 }
            dataManager.entries[i].last_studied_date = nil
        }
    }
    dataManager.objectWillChange.send()
    allEntries = dataManager.entries
}

private func resetCheckedMeanings() {
    for i in dataManager.entries.indices {
        if !(dataManager.entries[i].meanings_completed.isEmpty) {
            dataManager.entries[i].meanings_completed.removeAll()
        }
    }
    dataManager.objectWillChange.send()
    allEntries = dataManager.entries
}
    
    private func startStudy() {
        guard selectedGroup != nil else { return }
        // 필요 시 다음 화면에서 참조할 플래그는 유지
        UserDefaults.standard.set(selectedMode == .basic, forKey: "StartExperimentalAnimation")
        // ✅ 즉시 네비게이션 (전환 애니메이션 비활성 + 즉시 커밋)
        var txn = Transaction(); txn.disablesAnimations = true
        withTransaction(txn) { navigateToStudy = true }
        CATransaction.flush()
    }
}

struct BasicStudyPlaceholderView: View {
    let title: String
    var body: some View {
        VStack(spacing: 16) {
            Text("기본형 모드")
                .font(.headline)
                .fontWeight(.semibold)
            Text("기본형 선택 시에는 이 화면으로 이동합니다. (핵심구문 선택은 StudyViewPoint로 이동)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// 대소문자 무관 DB 체크 함수
private func checkDB() {
    let possibleFileNames = ["db_root", "DB_root", "DB_ROOT"]
    
    for fileName in possibleFileNames {
        if let url = Bundle.main.url(forResource: fileName, withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            print("✅ \(fileName).json 파일 확인됨, count = \(arr.count)")
            return
        }
    }
    
    print("❌ JSON 파일을 찾을 수 없습니다.")
}

// MARK: - 세부 진도 뷰
struct ProgressDetailView: View {
    let entries: [RootEntry]
    @EnvironmentObject var dataManager: WordDataManager
    @Environment(\.dismiss) private var dismiss
    @State private var selectedFilter: StudyFilter = .all

    var filteredEntries: [RootEntry] {
        switch selectedFilter {
        case .all: return entries
        case .unstudied:
            return entries.filter { entry in
                if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                    let done = dataManager.entries[idx].meanings_completed.count
                    return done == 0
                }
                return true
            }
        case .completed:
            return entries.filter { entry in
                if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                    let done = dataManager.entries[idx].meanings_completed.count
                    let total = dataManager.entries[idx].wordMeans.count
                    return total > 0 && done >= total
                }
                return false
            }
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // 필터 선택
                    HStack(spacing: 12) {
                        ForEach(StudyFilter.allCases) { filter in
                            Button(action: {
                                selectedFilter = filter
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: filter.systemImage)
                                        .font(.caption)
                                    
                                    Text(filter.rawValue)
                                        .font(.caption)
                                    
                                    Text("(\(filteredCount(for: filter)))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    selectedFilter == filter ?
                                    Color.blue : Color.clear
                                )
                                .foregroundStyle(
                                    selectedFilter == filter ?
                                    .white : .primary
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.horizontal)
                    
                    // 단어 목록
                    LazyVStack(spacing: 12) {
                        ForEach(filteredEntries.indices, id: \.self) { index in
                            wordProgressCard(filteredEntries[index])
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .navigationTitle("학습 진도 상세")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("완료") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func filteredCount(for filter: StudyFilter) -> Int {
        switch filter {
        case .all: return entries.count
        case .unstudied:
            return entries.filter { (dataManager.meaningsCompleted[$0.word]?.count ?? 0) == 0 }.count
        case .completed:
            return entries.filter { entry in
                let total = dataManager.entries.first(where: { $0.word == entry.word })?.wordMeans.count ?? 0
                let done = dataManager.meaningsCompleted[entry.word]?.count ?? 0
                return total > 0 && done >= total
            }.count
        }
    }
    
    private func wordProgressCard(_ entry: RootEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.word)
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text({
                        if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                            let total = dataManager.entries[idx].wordMeans.count
                            let done = dataManager.meaningsCompleted[entry.word]?.count ?? 0
                            if total > 0 && done >= total { return "완료" }
                            if done > 0 { return "진행중" }
                        }
                        return "미학습"
                    }())
                    .font(.caption)
                    .foregroundStyle(
                        {
                            if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                                let total = dataManager.entries[idx].wordMeans.count
                                let done = dataManager.meaningsCompleted[entry.word]?.count ?? 0
                                if total > 0 && done >= total { return Color.green }
                                if done > 0 { return Color.orange }
                                return Color.secondary
                            }
                            return Color.secondary
                        }()
                    )

                    if entry.last_studied_date != nil {
                        Text(entry.lastStudiedText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // 진도 바
            if !entry.wordMeans.isEmpty {
                HStack(spacing: 4) {
                    Text("의미 진도:")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    ProgressView(
                        value: {
                            if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                                let done = dataManager.entries[idx].meanings_completed.count
                                let total = dataManager.entries[idx].wordMeans.count
                                return total > 0 ? Double(done) / Double(total) : 0
                            }
                            return 0
                        }(),
                        total: 1.0
                    )
                    .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                    .frame(height: 4)

                    Text({
                        if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                            let done = dataManager.entries[idx].meanings_completed.count
                            let total = (idx < dataManager.entries.count) ? dataManager.entries[idx].wordMeans.count : 0
                            return "\(done)/\(total)"
                        }
                        return "0/0"
                    }())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }

            // 의미별 상태
            if !entry.wordMeans.isEmpty {
                HStack(spacing: 8) {
                    ForEach(entry.wordMeans, id: \.index) { meaningData in
                        let isDone: Bool = {
                            if let idx = dataManager.entries.firstIndex(where: { $0.word == entry.word }) {
                                return dataManager.entries[idx].meanings_completed.contains(meaningData.index)
                            }
                            return false
                        }()
                        Circle()
                            .fill(isDone ? Color.green : Color.gray.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }

                    if entry.study_count > 0 {
                        Text("학습 \(entry.study_count)회")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(UIColor.systemGray6).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}



struct ResetOptionsSheet: View {
    let resetAllAction: () -> Void
    let resetStudiedAction: () -> Void
    let resetCheckedAction: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationView {
            List {
                Section {
                    Button("전체 단어 리셋", role: .destructive) { resetAllAction(); dismiss() }
                    Button("학습 단어 리셋", role: .destructive) { resetStudiedAction(); dismiss() }
                    Button("체크한 것 리셋", role: .destructive) { resetCheckedAction(); dismiss() }
                }
            }
            .navigationTitle("학습 기록 리셋")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("닫기") { dismiss() } } }
        }
    }
}
