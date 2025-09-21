import Foundation
import CryptoKit

class WordDataManager: ObservableObject {
    static let shared = WordDataManager()
    @Published var entries: [RootEntry] = []
    @Published private(set) var meaningsCompleted: [Int: Set<Int>] = [:]
    private let fileName = "db_root.json"
    
    init() {
        loadData()
    }
    
    // 데이터 로드 (Bundle ↔︎ Documents 동기화 후 로드)
    private func loadData() {
        let documentsURL = getDocumentsDirectory()
        let fileURL = documentsURL.appendingPathComponent(fileName)

        // 1) 번들 ↔︎ 도큐먼트 동기화 (해시 비교)
        ensureLatestJSONUpToDate(docURL: fileURL)

        // 2) 경로/존재 여부 로그
        let exists = FileManager.default.fileExists(atPath: fileURL.path)
        print("[PATH] Documents exists=\(exists) → \(fileURL.path)")

        // 3) Documents에서 로드
        do {
            let data: Data = try Data(contentsOf: fileURL)

            // 3-a) RAW JSON 점검 (decode 이전) — advent/abstract 의 원시 값 확인
            do {
                let any = try JSONSerialization.jsonObject(with: data, options: [])
                if let arr = any as? [[String: Any]] {
                    if let rawAdvent = arr.first(where: { ($0["Word"] as? String)?.lowercased() == "advent" }) {
                        print("[RAW advent] mapped_rootexam:", rawAdvent["mapped_rootexam"] ?? "nil",
                              "| mapped_rootkexam:", rawAdvent["mapped_rootkexam"] ?? "nil")
                    } else {
                        print("[RAW advent] not found")
                    }
                    if let rawAbstract = arr.first(where: { ($0["Word"] as? String)?.lowercased() == "abstract" }) {
                        print("[RAW abstract] mapped_rootexam:", rawAbstract["mapped_rootexam"] ?? "nil",
                              "| mapped_rootkexam:", rawAbstract["mapped_rootkexam"] ?? "nil")
                    } else {
                        print("[RAW abstract] not found")
                    }
                } else {
                    print("[RAW] Top-level is not an array of dictionaries")
                }
            } catch {
                print("[RAW] JSONSerialization error:", error)
            }

            // 3-b) 디코딩
            let decoder: Foundation.JSONDecoder = .init()
            let decodedEntries: [RootEntry] = try decoder.decode([RootEntry].self, from: data)
            self.entries = decodedEntries.sorted { a, b in
                switch (a.codeNumber, b.codeNumber) {
                case let (x?, y?) where x != y: return x < y
                case (nil, _?): return false
                case (_?, nil): return true
                default: return a.word < b.word
                }
            }
            print("✅ 데이터 로드 성공: \(entries.count)개 항목")

            // 3-c) 디코딩 결과 검증 (CHECK)
            if let e1 = self.entries.first(where: { $0.word.lowercased() == "advent" }) {
                print("[CHECK advent]",
                      "matched=\(e1.matched_worddiv_f ?? "nil")",
                      "root1=\(e1.mapped_rootword1 ?? "nil")",
                      "mean=\(e1.mapped_rootmean ?? "nil")",
                      "exam=\(e1.mapped_rootexam ?? "nil")",
                      "kexam=\(e1.mapped_rootkexam ?? "nil")")
            } else {
                print("[CHECK advent] not found")
            }
            if let e2 = self.entries.first(where: { $0.word.lowercased() == "abstract" }) {
                print("[CHECK abstract]",
                      "matched=\(e2.matched_worddiv_f ?? "nil")",
                      "root1=\(e2.mapped_rootword1 ?? "nil")",
                      "mean=\(e2.mapped_rootmean ?? "nil")",
                      "exam=\(e2.mapped_rootexam ?? "nil")",
                      "kexam=\(e2.mapped_rootkexam ?? "nil")")
            } else {
                print("[CHECK abstract] not found")
            }
        } catch {
            print("❌ 데이터 로드 실패: \(error)")
            entries = []
        }
    }
    
    // Bundle에서 Documents로 복사
    private func copyFromBundle() {
        let possibleFileNames = ["db_root", "DB_root", "DB_ROOT"]
        
        for bundleFileName in possibleFileNames {
            if let bundleURL = Bundle.main.url(forResource: bundleFileName, withExtension: "json") {
                let documentsURL = getDocumentsDirectory()
                let destinationURL = documentsURL.appendingPathComponent(fileName)
                
                do {
                    try FileManager.default.copyItem(at: bundleURL, to: destinationURL)
                    print("✅ Bundle에서 Documents로 복사 완료: \(bundleFileName).json")
                    return
                } catch {
                    print("❌ 파일 복사 실패: \(error)")
                }
            }
        }
        print("❌ Bundle에서 JSON 파일을 찾을 수 없습니다")
    }
    
    // 번들 ↔︎ 도큐먼트 JSON 최신 동기화 (SHA256 비교)
    private func ensureLatestJSONUpToDate(docURL: URL) {
        let possibleFileNames = ["db_root", "DB_root", "DB_ROOT"]
        guard let bundleURL = possibleFileNames.compactMap({ Bundle.main.url(forResource: $0, withExtension: "json") }).first else {
            print("❌ Bundle에서 JSON 파일을 찾을 수 없습니다 (ensureLatestJSONUpToDate)")
            return
        }
        print("[PATH] Bundle → \(bundleURL.path)")

        do {
            let bunData = try Data(contentsOf: bundleURL)
            let bunHash = sha256(of: bunData)

            if FileManager.default.fileExists(atPath: docURL.path) {
                let docData = try Data(contentsOf: docURL)
                let docHash = sha256(of: docData)
                print("[HASH] bundle=\(bunHash.prefix(10))… | documents=\(docHash.prefix(10))…")

                if bunHash != docHash {
                    // 최신 번들로 교체
                    try FileManager.default.removeItem(at: docURL)
                    try bunData.write(to: docURL, options: .atomic)
                    print("✅ Documents JSON을 번들 최신본으로 교체했습니다.")
                } else {
                    print("[HASH] 동일 — 교체하지 않음")
                }
            } else {
                try bunData.write(to: docURL, options: .atomic)
                print("✅ Bundle에서 Documents로 복사 완료 (신규 생성)")
            }
        } catch {
            print("❌ ensureLatestJSONUpToDate 실패: \(error)")
        }
    }

    private func sha256(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
    
    // Documents 디렉토리 경로
    private func getDocumentsDirectory() -> URL {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        return paths[0]
    }
    
    // MARK: - Completion Tracking
    func markMeaningCompleted(entryIndex: Int, meaningIndex: Int) {
        guard entryIndex >= 0 && entryIndex < entries.count else { return }
        var set = meaningsCompleted[entryIndex, default: []]
        set.insert(meaningIndex)
        meaningsCompleted[entryIndex] = set
    }
    
    func isMeaningCompleted(entryIndex: Int, meaningIndex: Int) -> Bool {
        meaningsCompleted[entryIndex]?.contains(meaningIndex) ?? false
    }
    
    func totalCompletedCount() -> Int {
        meaningsCompleted.values.reduce(0) { $0 + $1.count }
    }
    
    // 특정 항목의 핵심문구 업데이트 (기존 함수)
    func updateKeyPhrase(entryIndex: Int, meaningIndex: Int, newEngPhrase: String, newKorPhrase: String) {
        guard entryIndex < entries.count else { return }
        
        let updatedEntry = createUpdatedEntry(
            from: entries[entryIndex],
            meaningIndex: meaningIndex,
            newEngPhrase: newEngPhrase,
            newKorPhrase: newKorPhrase
        )
        
        if let updated = updatedEntry {
            entries[entryIndex] = updated
            saveData()
            
            // 자동 완료 마킹: 영/한 모두 비어있지 않으면 완료 처리
            if !newEngPhrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
               !newKorPhrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                markMeaningCompleted(entryIndex: entryIndex, meaningIndex: meaningIndex)
            }
        }
    }
    
    // Test2용: 사용자가 선택한 핵심문구 업데이트
    func updateUserSelectedKeyPhrase(entryIndex: Int, meaningIndex: Int, eng: String, kor: String) {
        guard entryIndex < entries.count else {
            print("❌ Invalid entryIndex: \(entryIndex)")
            return
        }
        
        let updatedEntry = createUpdatedEntry(
            from: entries[entryIndex],
            meaningIndex: meaningIndex,
            newEngPhrase: eng,
            newKorPhrase: kor
        )
        
        if let updated = updatedEntry {
            entries[entryIndex] = updated
            saveData()
            
            print("✅ 사용자 선택 핵심문구 저장 완료 - Entry: \(entryIndex), Meaning: \(meaningIndex)")
            print("   영어: \(eng)")
            print("   한국어: \(kor)")
        } else {
            print("❌ 핵심문구 업데이트 실패")
        }
    }
    
    // JSON 기반으로 Entry 업데이트 - 안전한 방식
    private func createUpdatedEntry(from original: RootEntry, meaningIndex: Int, newEngPhrase: String, newKorPhrase: String) -> RootEntry? {
        do {
            // 원본을 JSON으로 변환
            let encoder: Foundation.JSONEncoder = .init()
            let data = try encoder.encode(original)
            var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            
            // meaningIndex에 따라 해당하는 필드 업데이트
            switch meaningIndex {
            case 1:
                json["wordexam1_s"] = newEngPhrase
                json["wordkexam1_s"] = newKorPhrase
            case 2:
                json["wordexam2_s"] = newEngPhrase
                json["wordkexam2_s"] = newKorPhrase
            case 3:
                json["wordexam3_s"] = newEngPhrase
                json["wordkexam3_s"] = newKorPhrase
            case 4:
                json["wordexam4_s"] = newEngPhrase
                json["wordkexam4_s"] = newKorPhrase
            default:
                print("❌ Invalid meaningIndex: \(meaningIndex)")
                return nil
            }
            
            // 수정된 JSON을 다시 RootEntry로 변환
            let updatedData = try JSONSerialization.data(withJSONObject: json)
            let decoder: Foundation.JSONDecoder = .init()
            let updatedEntry: RootEntry = try decoder.decode(RootEntry.self, from: updatedData)
            
            return updatedEntry
            
        } catch {
            print("❌ RootEntry 업데이트 실패: \(error)")
            return nil
        }
    }
    
    // 데이터 저장
    private func saveData() {
        let documentsURL = getDocumentsDirectory()
        let fileURL = documentsURL.appendingPathComponent(fileName)
        
        do {
            let encoder: Foundation.JSONEncoder = .init()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(entries)
            try data.write(to: fileURL)
            print("✅ 데이터 저장 완료")
        } catch {
            print("❌ 데이터 저장 실패: \(error)")
        }
    }
}
