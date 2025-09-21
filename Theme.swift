import SwiftUI

enum Typo {
  static let hint = Font.caption      // “학습 선택” 같은 힌트 용
  static let sectionTitle = Font.headline
}
enum Palette {
  static let hint = Color(UIColor.tertiaryLabel)   // 덜 보이는 텍스트
  static let hintFaint = Color(UIColor.quaternaryLabel)
}
struct HintStyle: ViewModifier {
  func body(content: Content) -> some View {
    content.font(Typo.hint).foregroundStyle(Palette.hint)
  }
}
extension View {
  func hintStyle() -> some View { modifier(HintStyle()) }
}
