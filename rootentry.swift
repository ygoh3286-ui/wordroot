import Foundation

// MARK: - Case-insensitive decoding helpers
struct CaseInsensitiveCodingKey: CodingKey {
    let stringValue: String
    init?(stringValue: String) { self.stringValue = stringValue }
    var intValue: Int? { nil }
    init?(intValue: Int) { return nil }
}


extension KeyedDecodingContainer where K == CaseInsensitiveCodingKey {
    /// Return a key in the container that matches rawKey ignoring case
    func key(matching rawKey: String) -> K? {
        let target = rawKey.lowercased()
        return allKeys.first { $0.stringValue.lowercased() == target }
    }

    /// Decode required String for rawKey, treating empty/"nan" (any case) as invalid
    func decodeCIRequiredString(forRawKey rawKey: String) throws -> String {
        guard let k = key(matching: rawKey) else {
            throw DecodingError.keyNotFound(
                CaseInsensitiveCodingKey(stringValue: rawKey)!,
                .init(codingPath: codingPath, debugDescription: "Missing required key \(rawKey)")
            )
        }
        let raw = try decode(String.self, forKey: k)
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty || t.lowercased() == "nan" {
            throw DecodingError.dataCorrupted(
                .init(codingPath: codingPath + [k], debugDescription: "Empty or NaN for required key \(rawKey)")
            )
        }
        return t
    }

    /// Decode optional String for rawKey, mapping empty/"nan" (any case) to nil
    func decodeCIOptionalString(forRawKey rawKey: String) -> String? {
        guard let k = key(matching: rawKey) else { return nil }
        guard let v = try? decodeIfPresent(String.self, forKey: k) else { return nil }
        let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
        return (t.isEmpty || t.lowercased() == "nan") ? nil : t
    }
}

struct RootEntry: Codable, Identifiable {
    let id = UUID()

    // 필수 필드
    let word: String
    
    // 상단 헤더용
    let matched_worddiv_f: String?
    let mapped_rootmean: String?
    let mapped_rootword1: String?
    let mapped_rootexam: String?
    let mapped_rootkexam: String?
    
    // 어근들 (최대 3개)
    let worddiv1_f: String?
    let worddiv1_m: String?
    let worddiv2_f: String?
    let worddiv2_m: String?
    let worddiv3_f: String?
    let worddiv3_m: String?
    
    // 어근 조합 의미들
    let worddivM1: String?
    let worddivM2: String?
    let worddivM3: String?
    
    // 단어 의미들
    let wordMean1: String?
    let wordMean2: String?
    let wordMean3: String?
    let wordMean4: String?
    
    // 핵심 문구들
    let wordexam1_s: String?
    let wordkexam1_s: String?
    let wordexam2_s: String?
    let wordkexam2_s: String?
    let wordexam3_s: String?
    let wordkexam3_s: String?
    let wordexam4_s: String?
    let wordkexam4_s: String?
    
    // 긴 예문들
    let wordExam1: String?
    let wordKExam1: String?
    let wordExam2: String?
    let wordKExam2: String?
    let wordExam3: String?
    let wordKExam3: String?
    let wordExam4: String?
    let wordKExam4: String?
    let mapped_rootpart: String?

    // 정렬 등에 쓰는 원본 WordNO (문자열로 들어올 수 있음)
    let wordNO_raw: String?
    
    // 사용자 학습 데이터 (StudyViewPoint에서 선택한 것)
    var user_selected_exam1_s: String?
    var user_selected_kexam1_s: String?
    var user_selected_exam2_s: String?
    var user_selected_kexam2_s: String?
    var user_selected_exam3_s: String?
    var user_selected_kexam3_s: String?
    var user_selected_exam4_s: String?
    var user_selected_kexam4_s: String?
    
    // 학습 진도 메타데이터
    var last_studied_date: Date?
    var study_count: Int
    var meanings_completed: Set<Int> // 완료한 의미 인덱스들
    var is_favorite: Bool

    enum CodingKeys: String, CodingKey {
        case word = "Word"
        case matched_worddiv_f = "matched_worddiv_f"
        case mapped_rootmean = "mapped_rootmean"
        case mapped_rootword1 = "mapped_rootword1"
        case mapped_rootexam = "mapped_rootexam"
        case mapped_rootkexam = "mapped_rootkexam"
        case worddiv1_f = "worddiv1_f"
        case worddiv1_m = "worddiv1_m"
        case worddiv2_f = "worddiv2_f"
        case worddiv2_m = "worddiv2_m"
        case worddiv3_f = "worddiv3_f"
        case worddiv3_m = "worddiv3_m"
        case worddivM1 = "worddivM1"
        case worddivM2 = "worddivM2"
        case worddivM3 = "worddivM3"
        case wordMean1 = "WordMean1"
        case wordMean2 = "WordMean2"
        case wordMean3 = "WordMean3"
        case wordMean4 = "WordMean4"
        case wordexam1_s = "wordexam1_s"
        case wordkexam1_s = "wordkexam1_s"
        case wordexam2_s = "wordexam2_s"
        case wordkexam2_s = "wordkexam2_s"
        case wordexam3_s = "wordexam3_s"
        case wordkexam3_s = "wordkexam3_s"
        case wordexam4_s = "wordexam4_s"
        case wordkexam4_s = "wordkexam4_s"
        case wordExam1 = "WordExam1"
        case wordKExam1 = "WordKExam1"
        case wordExam2 = "WordExam2"
        case wordKExam2 = "WordKExam2"
        case wordExam3 = "WordExam3"
        case wordKExam3 = "WordKExam3"
        case wordExam4 = "WordExam4"
        case wordKExam4 = "WordKExam4"
        case mapped_rootpart = "mapped_rootpart"
        
        // 사용자 학습 데이터는 JSON에 없을 수 있으므로 CodingKeys에 포함하지 않음
        // 런타임에 기본값으로 초기화
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CaseInsensitiveCodingKey.self)

        // 필수 필드 (대소문자 무시)
        self.word = try c.decodeCIRequiredString(forRawKey: "Word")

        // 옵션 필드들 (빈 문자열 / "nan" -> nil)
        self.matched_worddiv_f = c.decodeCIOptionalString(forRawKey: "matched_worddiv_f")
        self.mapped_rootmean   = c.decodeCIOptionalString(forRawKey: "mapped_rootmean")
        self.mapped_rootword1  = c.decodeCIOptionalString(forRawKey: "mapped_rootword1")
        self.mapped_rootexam   = c.decodeCIOptionalString(forRawKey: "mapped_rootexam")
        self.mapped_rootkexam  = c.decodeCIOptionalString(forRawKey: "mapped_rootkexam")

        self.worddiv1_f = c.decodeCIOptionalString(forRawKey: "worddiv1_f")
        self.worddiv1_m = c.decodeCIOptionalString(forRawKey: "worddiv1_m")
        self.worddiv2_f = c.decodeCIOptionalString(forRawKey: "worddiv2_f")
        self.worddiv2_m = c.decodeCIOptionalString(forRawKey: "worddiv2_m")
        self.worddiv3_f = c.decodeCIOptionalString(forRawKey: "worddiv3_f")
        self.worddiv3_m = c.decodeCIOptionalString(forRawKey: "worddiv3_m")

        self.worddivM1 = c.decodeCIOptionalString(forRawKey: "worddivM1")
        self.worddivM2 = c.decodeCIOptionalString(forRawKey: "worddivM2")
        self.worddivM3 = c.decodeCIOptionalString(forRawKey: "worddivM3")

        self.wordMean1 = c.decodeCIOptionalString(forRawKey: "WordMean1")
        self.wordMean2 = c.decodeCIOptionalString(forRawKey: "WordMean2")
        self.wordMean3 = c.decodeCIOptionalString(forRawKey: "WordMean3")
        self.wordMean4 = c.decodeCIOptionalString(forRawKey: "WordMean4")

        self.wordexam1_s = c.decodeCIOptionalString(forRawKey: "wordexam1_s")
        self.wordkexam1_s = c.decodeCIOptionalString(forRawKey: "wordkexam1_s")
        self.wordexam2_s = c.decodeCIOptionalString(forRawKey: "wordexam2_s")
        self.wordkexam2_s = c.decodeCIOptionalString(forRawKey: "wordkexam2_s")
        self.wordexam3_s = c.decodeCIOptionalString(forRawKey: "wordexam3_s")
        self.wordkexam3_s = c.decodeCIOptionalString(forRawKey: "wordkexam3_s")
        self.wordexam4_s = c.decodeCIOptionalString(forRawKey: "wordexam4_s")
        self.wordkexam4_s = c.decodeCIOptionalString(forRawKey: "wordkexam4_s")

        self.wordExam1 = c.decodeCIOptionalString(forRawKey: "WordExam1")
        self.wordKExam1 = c.decodeCIOptionalString(forRawKey: "WordKExam1")
        self.wordExam2 = c.decodeCIOptionalString(forRawKey: "WordExam2")
        self.wordKExam2 = c.decodeCIOptionalString(forRawKey: "WordKExam2")
        self.wordExam3 = c.decodeCIOptionalString(forRawKey: "WordExam3")
        self.wordKExam3 = c.decodeCIOptionalString(forRawKey: "WordKExam3")
        self.wordExam4 = c.decodeCIOptionalString(forRawKey: "WordExam4")
        self.wordKExam4 = c.decodeCIOptionalString(forRawKey: "WordKExam4")

        self.mapped_rootpart = c.decodeCIOptionalString(forRawKey: "mapped_rootpart")
        self.wordNO_raw = c.decodeCIOptionalString(forRawKey: "WordNO")

        // 사용자 학습 데이터 기본값
        self.user_selected_exam1_s = nil
        self.user_selected_kexam1_s = nil
        self.user_selected_exam2_s = nil
        self.user_selected_kexam2_s = nil
        self.user_selected_exam3_s = nil
        self.user_selected_kexam3_s = nil
        self.user_selected_exam4_s = nil
        self.user_selected_kexam4_s = nil

        // 학습 메타데이터 기본값
        self.last_studied_date = nil
        self.study_count = 0
        self.meanings_completed = []
        self.is_favorite = false
    }
    
    // MARK: - 계산된 속성들
    
    var codeNumber: Int? {
        guard let mapped_rootpart else { return nil }
        // NFC normalize
        let nfc = mapped_rootpart.precomposedStringWithCanonicalMapping
        // Remove zero-width + whitespace/punctuation/symbols
        let zeroWidth: Set<UnicodeScalar> = [
            UnicodeScalar(0x200B)!, UnicodeScalar(0x200C)!,
            UnicodeScalar(0x200D)!, UnicodeScalar(0xFEFF)!,
            UnicodeScalar(0x2060)!
        ]
        let dropSet = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        let filteredScalars = nfc.unicodeScalars.filter { sc in
            if zeroWidth.contains(sc) { return false }
            if dropSet.contains(sc) { return false }
            return true
        }
        let filtered = String(String.UnicodeScalarView(filteredScalars))
        // Collect first two digits (supports fullwidth digits)
        var digits: [Int] = []
        for ch in filtered where digits.count < 2 {
            if let v = ch.wholeNumberValue { digits.append(v) }
        }
        guard digits.count > 0 else { return nil }
        let number = (digits.count >= 2) ? (digits[0]*10 + digits[1]) : digits[0]
        return number
    }

    var codeTwoDigit: String? {
        guard let mapped_rootpart else { return nil }
        // NFC normalize
        let nfc = mapped_rootpart.precomposedStringWithCanonicalMapping
        // Remove zero-width + whitespace/punctuation/symbols
        let zeroWidth: Set<UnicodeScalar> = [
            UnicodeScalar(0x200B)!, UnicodeScalar(0x200C)!,
            UnicodeScalar(0x200D)!, UnicodeScalar(0xFEFF)!,
            UnicodeScalar(0x2060)!
        ]
        let dropSet = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        let filteredScalars = nfc.unicodeScalars.filter { sc in
            if zeroWidth.contains(sc) { return false }
            if dropSet.contains(sc) { return false }
            return true
        }
        let filtered = String(String.UnicodeScalarView(filteredScalars))
        var digits: [Character] = []
        for ch in filtered where digits.count < 2 {
            if ch.wholeNumberValue != nil { digits.append(ch) }
        }
        return digits.isEmpty ? nil : String(digits)
    }
    
    // 어근 조각들 배열
    var wordDivs: [(f: String, m: String?)] {
        let divs = [
            (worddiv1_f, worddiv1_m),
            (worddiv2_f, worddiv2_m),
            (worddiv3_f, worddiv3_m)
        ]
        return divs.compactMap { (f, m) in
            guard let f = f else { return nil }
            return (f, m)
        }
    }
    
    // MARK: - 학습 상태 체크 프로퍼티들
    
    // 전체 학습 완료 여부
    var isFullyStudied: Bool {
        return !meanings_completed.isEmpty && meanings_completed.count == wordMeans.count
    }
    
    // 학습 진도 (0.0 ~ 1.0)
    var studyProgress: Double {
        guard !wordMeans.isEmpty else { return 0.0 }
        return Double(meanings_completed.count) / Double(wordMeans.count)
    }
    
    // 학습 상태 텍스트
    var studyStatusText: String {
        if isFullyStudied {
            return "학습 완료"
        } else if !meanings_completed.isEmpty {
            return "학습 중 (\(meanings_completed.count)/\(wordMeans.count))"
        } else {
            return "미학습"
        }
    }
    
    // 마지막 학습 일자 표시
    var lastStudiedText: String {
        guard let date = last_studied_date else { return "학습 이력 없음" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }
    
    // 단어 의미 배열 (인덱스와 함께)
    var wordMeans: [(index: Int, meaning: String)] {
        let means = [
            (1, wordMean1),
            (2, wordMean2),
            (3, wordMean3),
            (4, wordMean4)
        ]
        return means.compactMap { index, meaning in
            guard let meaning = meaning else { return nil }
            return (index, meaning)
        }
    }
    
    // 특정 인덱스의 핵심 문구 쌍 (사용자 선택 우선)
    func getKeyPhrases(for index: Int) -> (eng: String, kor: String)? {
        // 1순위: 사용자가 StudyViewPoint에서 선택한 것
        let userSelected: (eng: String?, kor: String?)
        switch index {
        case 1:
            userSelected = (user_selected_exam1_s, user_selected_kexam1_s)
        case 2:
            userSelected = (user_selected_exam2_s, user_selected_kexam2_s)
        case 3:
            userSelected = (user_selected_exam3_s, user_selected_kexam3_s)
        case 4:
            userSelected = (user_selected_exam4_s, user_selected_kexam4_s)
        default:
            return nil
        }
        
        if let userEng = userSelected.eng, !userEng.isEmpty,
           let userKor = userSelected.kor, !userKor.isEmpty {
            return (userEng, userKor)
        }
        
        // 2순위: 기본 데이터 (JSON에서 로드된 것)
        switch index {
        case 1:
            guard let eng = wordexam1_s, let kor = wordkexam1_s else { return nil }
            return (eng, kor)
        case 2:
            guard let eng = wordexam2_s, let kor = wordkexam2_s else { return nil }
            return (eng, kor)
        case 3:
            guard let eng = wordexam3_s, let kor = wordkexam3_s else { return nil }
            return (eng, kor)
        case 4:
            guard let eng = wordexam4_s, let kor = wordkexam4_s else { return nil }
            return (eng, kor)
        default:
            return nil
        }
    }
    
    // 특정 인덱스의 긴 예문 쌍
    func getLongExamples(for index: Int) -> (eng: String, kor: String)? {
        switch index {
        case 1:
            guard let eng = wordExam1, let kor = wordKExam1 else { return nil }
            return (eng, kor)
        case 2:
            guard let eng = wordExam2, let kor = wordKExam2 else { return nil }
            return (eng, kor)
        case 3:
            guard let eng = wordExam3, let kor = wordKExam3 else { return nil }
            return (eng, kor)
        case 4:
            guard let eng = wordExam4, let kor = wordKExam4 else { return nil }
            return (eng, kor)
        default:
            return nil
        }
    }
    
    // 특정 인덱스의 어근 조합 의미 (worddivM)
    func getWorddivM(for index: Int) -> String? {
        switch index {
        case 1:
            return worddivM1
        case 2:
            return worddivM2
        case 3:
            return worddivM3
        default:
            return nil
        }
    }
}

// MARK: - View-facing aliases (non-optional)
extension RootEntry {
    /// StudyViewRoot용 안전 래퍼들 (옵셔널 → 빈 문자열/기본값)
    var wordroot1: String { mapped_rootword1 ?? "" }
    var matched_worddiv_f_str: String { matched_worddiv_f ?? "" }
    var mapped_rootmean_str: String { mapped_rootmean ?? "" }
    var mapped_rootkexam_str: String { mapped_rootkexam ?? "" }
    var mapped_rootexam_str: String { mapped_rootexam ?? "" }

    /// StudyViewRoot에서 요구하는 소문자 표기 별칭
    var wordmean1: String { wordMean1 ?? "" }
    var wordmean2: String { wordMean2 ?? "" }

    /// 정렬용 넘버: DB의 WordNO가 우선, 없으면 mapped_rootpart에서 도출
    var wordno: Int {
        if let raw = wordNO_raw?.trimmingCharacters(in: .whitespacesAndNewlines),
           let n = Int(raw) { return n }
        if let n = codeNumber { return n }
        return Int.max
    }
}
