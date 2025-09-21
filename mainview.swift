import SwiftUI

// MARK: - 앱 시작 시 보이는 메인 화면
struct MainView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Wordroot")
                    .font(.system(size: 28, weight: .bold)) // 큰 제목
                    .foregroundColor(.primary)
                    .padding(.bottom, 30)

                // --- Study 버튼 ---
                NavigationLink {
                    StudyMain() // ✅ StudyMain 화면으로 이동
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "book.fill")
                            .imageScale(.medium)
                        Text("Study")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .foregroundColor(.white)
                    .background(.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.1), radius: 6, x: 0, y: 3)
                }

                // --- Test 버튼 (비활성) ---
                Button {
                    // 현재 동작 없음
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal")
                            .imageScale(.medium)
                        Text("Test")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .foregroundColor(.secondary)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                }
                .disabled(true) // 비활성 처리
            }
            .padding(.horizontal, 24) // 좌우 여백
            .padding(.vertical, 40)   // 상하 여백
        }
    }
}

#Preview {
    MainView()
}
