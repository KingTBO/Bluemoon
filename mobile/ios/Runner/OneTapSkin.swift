import ObjectiveC
import UIKit

/// 轻伴's one-tap sign-in sheet (本机号码一键登录), dressed like the app's own sheets.
///
/// The sheet is drawn by Alibaba's 号码认证 SDK (the carriers require it), which the China build gets through the
/// ali_auth plugin (mobile/tool/apply_brand.dart --edition cn). The plugin can only pass a few colours and offsets,
/// which left a centred title bar, a text-only 其他手机号登录 and a broken "agree first" card. So the plugin keeps
/// running the sign-in itself, and this file gives the SDK's page model (TXCustomModel) its look just after the plugin
/// has built it: Tengbo's pick "A" (/mnt/project-files/fasting-app/china/one-tap/one-tap-options.png) with the grabber,
/// 登录 and its line at the left, ✕ at the right, the number, a yellow and a grey capsule, and the agreement.
///
/// Nothing here links against the SDK: the plugin's class is looked up by name and the model is set by key, so
/// Bluemoon (no SDK, no plugin) compiles the same file and never runs it. Every key below is a property in the SDK's
/// TXCustomModel.h (ATAuthSDK 2.14.18); one that a later SDK drops is skipped (and logged), never a crash.
///
/// Dart asks for the dressing with the "qbLook" entry of the plugin's settings (lib/cn/one_tap_ali.dart); without it
/// the model stays as the plugin made it. The look is checked in the simulator, not on a phone in China:
/// .github/workflows/ios-cn.yml, job "preview".
final class OneTapSkin: NSObject {
  static let shared = OneTapSkin()
  private static var installed = false

  /// ✕ and 其他手机号登录 answer through the plugin's own button event (code 700005 with the button's tag).
  private static let closeTag = 1, otherTag = 2

  private var target: AnyObject?
  private var action: Selector?
  private var parts: Parts?
  private var logged = false

  private struct Parts {
    let grab: UIView, head: UILabel, sub: UILabel, close: UIButton, other: UIButton
  }

  /// The app's colours (mobile/design/tokens.json), light and dark.
  private struct Tones {
    let bg, card, label, label2, label3, fill, fill2, tint, tintDown, onTint, link: UIColor
    init(dark: Bool) {
      func c(_ hex: UInt32, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
      }
      if dark {
        bg = c(0x000000); card = c(0x1C1C1E); label = c(0xFFFFFF); label2 = c(0xEBEBF5, 0.6); label3 = c(0xEBEBF5, 0.3)
        fill = c(0x767680, 0.24); fill2 = c(0x767680, 0.32); tint = c(0xFFD60A); tintDown = c(0xD9B608); onTint = c(0x000000)
        link = c(0xFFD60A)
      } else {
        bg = c(0xF2F2F7); card = c(0xFFFFFF); label = c(0x000000); label2 = c(0x3C3C43, 0.75); label3 = c(0x3C3C43, 0.3)
        fill = c(0x787880, 0.12); fill2 = c(0x787880, 0.2); tint = c(0xFFCC00); tintDown = c(0xD9AD00); onTint = c(0x000000)
        link = c(0x7A5C00)
      }
    }
  }

  /// Called once at launch (AppDelegate). Only 轻伴 has the plugin; anywhere else this does nothing.
  static func install() {
    guard !installed, let cls = NSClassFromString("PNSBuildModelUtils") else { return }
    let sel = NSSelectorFromString("buildModelWithStyle:target:selector:")
    guard let method = class_getClassMethod(cls, sel) else { return }
    typealias Build = @convention(c) (AnyObject, Selector, NSDictionary, AnyObject?, Selector?) -> Unmanaged<AnyObject>?
    let original = unsafeBitCast(method_getImplementation(method), to: Build.self)
    let dressed: @convention(block) (AnyObject, NSDictionary, AnyObject?, Selector?) -> AnyObject? = { me, settings, target, action in
      let model = original(me, sel, settings, target, action)?.takeUnretainedValue()
      if let model = model as? NSObject, let look = settings["qbLook"] as? [String: Any] {
        shared.dress(model, look: look, target: target, action: action)
      }
      return model
    }
    method_setImplementation(method, imp_implementationWithBlock(unsafeBitCast(dressed, to: AnyObject.self)))
    installed = true
  }

  private func dress(_ model: NSObject, look: [String: Any], target: AnyObject?, action: Selector?) {
    self.target = target
    self.action = action
    let t = Tones(dark: look["dark"] as? Bool ?? true)
    func text(_ key: String, _ or: String) -> String { look[key] as? String ?? or }
    func number(_ key: String, _ or: CGFloat) -> CGFloat { (look[key] as? NSNumber).map { CGFloat($0.doubleValue) } ?? or }
    let title = text("title", "登录"), lede = text("lede", ""), other = text("other", "其他手机号登录")
    let safe = number("bottom", 0), width = number("width", UIScreen.main.bounds.width)
    func set(_ key: String, _ value: Any) {
      // setValue(_:forKey:) stops the app on a name the model doesn't have, so ask first
      guard let first = key.first, model.responds(to: NSSelectorFromString("set\(first.uppercased())\(key.dropFirst()):")) else {
        NSLog("qingban one-tap: the SDK has no %@", key)
        return
      }
      model.setValue(value, forKey: key)
    }
    func block<B>(_ b: B) -> AnyObject { unsafeBitCast(b, to: AnyObject.self) }
    typealias Frame = @convention(block) (CGSize, CGSize, CGRect) -> CGRect

    // ---- where things sit, from the sheet's top (the app's sheets: lib/ui/sheet.dart) ----
    let ledeStyle = NSMutableParagraphStyle()
    ledeStyle.minimumLineHeight = 21
    ledeStyle.maximumLineHeight = 21
    if #available(iOS 14.0, *) { ledeStyle.lineBreakStrategy = .pushOut } // never a last line of one character
    let ledeText = NSAttributedString(string: lede, attributes: [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: t.label2, .paragraphStyle: ledeStyle])
    let ledeH: CGFloat = lede.isEmpty ? 0 : ceil(ledeText.boundingRect(with: CGSize(width: width - 32, height: 400), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
    let ledeY: CGFloat = 60
    let numberY: CGFloat = lede.isEmpty ? 72 : ledeY + ledeH + 22
    let sloganY = numberY + 42
    let loginY = sloganY + 38
    let otherY = loginY + 62
    let privacyY = otherY + 68
    let sheetH = privacyY + 40 + 20 + safe

    // ---- the sheet ----
    set("alertBarIsHidden", true)
    set("alertContentViewColor", t.bg)
    set("alertCornerRadiusArray", [34, 0, 0, 34]) // the SDK's order: top left, bottom left, bottom right, top right
    set("alertBlurViewColor", UIColor.black)
    set("alertBlurViewAlpha", 0.5)
    set("tapAuthPageMaskClosePage", true)
    let sheet: Frame = { screen, _, _ in CGRect(x: 0, y: screen.height - sheetH, width: screen.width, height: sheetH) }
    set("contentViewFrameBlock", block(sheet))

    // ---- the number, the carrier's line, the yellow button ----
    set("logoIsHidden", true)
    set("numberColor", t.label)
    set("numberFont", UIFont.systemFont(ofSize: 30, weight: .semibold))
    let numberAt: Frame = { _, parent, f in CGRect(x: (parent.width - f.width) / 2, y: numberY, width: f.width, height: f.height) }
    set("numberFrameBlock", block(numberAt))
    // the plugin puts the carrier's name in just before the page opens and keeps these letters' look
    set("sloganIsHidden", false)
    set("sloganText", NSAttributedString(string: "由运营商提供认证服务", attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: t.label2]))
    let sloganAt: Frame = { _, parent, f in CGRect(x: (parent.width - f.width) / 2, y: sloganY, width: f.width, height: f.height) }
    set("sloganFrameBlock", block(sloganAt))
    set("loginBtnText", NSAttributedString(string: text("button", "本机号码一键登录"), attributes: [.font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: t.onTint]))
    // active, agreement not ticked yet, pressed: not ticked looks the same, the card below asks
    set("loginBtnBgImgs", [OneTapSkin.pill(t.tint, 52), OneTapSkin.pill(t.tint, 52), OneTapSkin.pill(t.tintDown, 52)])
    let loginAt: Frame = { _, parent, _ in CGRect(x: 16, y: loginY, width: parent.width - 32, height: 52) }
    set("loginBtnFrameBlock", block(loginAt))
    set("changeBtnIsHidden", true) // our own grey capsule instead (below)

    // ---- the agreement: never ticked for the person ----
    set("checkBoxIsChecked", false)
    set("checkBoxIsHidden", false)
    set("checkBoxImages", [OneTapSkin.ring(t.label3), OneTapSkin.tick(t.tint, t.onTint)])
    set("checkBoxWH", 20)
    set("checkBoxVerticalCenter", false)
    set("expandAuthPageCheckedScope", true)
    set("privacyFont", UIFont.systemFont(ofSize: 13))
    set("privacyLineSpaceDp", 3)
    set("privacyColors", [t.label2, t.link])
    set("privacyOperatorColor", t.link)
    set("privacyOneColor", t.link)
    set("privacyTwoColor", t.link)
    set("privacyAlignment", NSTextAlignment.left.rawValue)
    set("privacyPreText", text("agreeBefore", "我已阅读并同意"))
    set("privacySufText", "")
    // the carrier's terms end the first line and ours start the second, on every width: left to itself the SDK
    // breaks anywhere, and a 375 pt phone began its second line with a lone 》
    set("privacyConectTexts", ["\n", "和", ""]) // 《运营商条款》 / 《用户协议》和《隐私政策》
    let privacyAt: Frame = { _, parent, f in CGRect(x: 16, y: privacyY, width: parent.width - 32, height: f.height) }
    set("privacyFrameBlock", block(privacyAt))

    // ---- not ticked and the yellow button tapped: one card that asks, 同意并登录 ticks and signs in ----
    set("privacyAlertIsNeedShow", true)
    set("privacyAlertIsNeedAutoLogin", true)
    set("privacyAlertCornerRadiusArray", [20, 20, 20, 20])
    set("privacyAlertBackgroundColor", t.card)
    set("privacyAlertAlpha", 1.0)
    set("privacyAlertTitleContent", text("agreeTitle", "请阅读并同意协议"))
    set("privacyAlertTitleFont", UIFont.systemFont(ofSize: 17, weight: .semibold))
    set("privacyAlertTitleColor", t.label)
    set("privacyAlertTitleBackgroundColor", t.card)
    set("privacyAlertTitleAlignment", NSTextAlignment.center.rawValue)
    set("privacyAlertContentFont", UIFont.systemFont(ofSize: 14))
    set("privacyAlertLineSpaceDp", 3)
    set("privacyAlertContentBackgroundColor", t.card)
    set("privacyAlertContentColors", [t.label2, t.link])
    set("privacyAlertOperatorColor", t.link)
    set("privacyAlertOneColor", t.link)
    set("privacyAlertTwoColor", t.link)
    set("privacyAlertContentAlignment", NSTextAlignment.left.rawValue)
    set("privacyAlertPreText", text("agreeLead", "登录即表示同意")) // left empty, the SDK repeats the sheet's own words
    set("privacyAlertSufText", "")
    set("privacyAlertBtnContent", text("agreeGo", "同意并登录"))
    set("privacyAlertBtnCornerRadius", 25)
    set("privacyAlertBtnBackgroundImages", [OneTapSkin.flat(t.tint), OneTapSkin.flat(t.tintDown)])
    set("privacyAlertButtonTextColors", [t.onTint, t.onTint])
    set("privacyAlertButtonFont", UIFont.systemFont(ofSize: 17, weight: .semibold))
    set("privacyAlertCloseButtonIsNeedShow", true)
    set("privacyAlertCloseButtonImage", OneTapSkin.cross(t.fill, t.label2))
    set("privacyAlertMaskIsNeedShow", true)
    set("tapPrivacyAlertMaskCloseAlert", true)
    set("privacyAlertMaskColor", UIColor.black)
    set("privacyAlertMaskAlpha", 0.5)
    let cardH: CGFloat = 200
    // just above the sheet, so it covers none of it (in the middle of the screen it sat on the sheet's title)
    let cardAt: Frame = { screen, _, _ in
      let w = min(screen.width - 48, 340)
      return CGRect(x: (screen.width - w) / 2, y: max(28, screen.height - sheetH - 16 - cardH), width: w, height: cardH)
    }
    set("privacyAlertFrameBlock", block(cardAt))
    let cardTitleAt: Frame = { _, card, _ in CGRect(x: 0, y: 24, width: card.width, height: 24) }
    set("privacyAlertTitleFrameBlock", block(cardTitleAt))
    let cardTextAt: Frame = { _, card, f in CGRect(x: 20, y: 60, width: card.width - 40, height: f.height) }
    set("privacyAlertPrivacyContentFrameBlock", block(cardTextAt))
    let cardButtonAt: Frame = { _, card, _ in CGRect(x: 20, y: card.height - 20 - 50, width: card.width - 40, height: 50) }
    set("privacyAlertButtonFrameBlock", block(cardButtonAt))
    let cardCloseAt: Frame = { _, card, _ in CGRect(x: card.width - 8 - 44, y: 8, width: 44, height: 44) }
    set("privacyAlertCloseFrameBlock", block(cardCloseAt))

    // ---- the page a 《协议》 link opens ----
    set("privacyNavColor", t.bg)
    set("privacyNavTitleColor", t.label)
    set("privacyNavTitleFont", UIFont.systemFont(ofSize: 17, weight: .semibold))
    set("privacyNavBackImage", OneTapSkin.chevron(t.label))

    // ---- ours: grabber, 登录 and its line, ✕, the grey capsule ----
    let add: @convention(block) (UIView) -> Void = { [weak self] page in
      guard let self = self else { return }
      let grab = UIView()
      grab.backgroundColor = t.label3
      grab.layer.cornerRadius = 2.5
      let head = UILabel()
      head.text = title
      head.font = .systemFont(ofSize: 22, weight: .bold)
      head.textColor = t.label
      head.accessibilityTraits = .header
      let sub = UILabel()
      sub.attributedText = ledeText
      sub.numberOfLines = 0
      let close = UIButton(type: .custom)
      close.setImage(OneTapSkin.cross(t.fill, t.label2), for: .normal)
      close.tag = OneTapSkin.closeTag
      close.accessibilityLabel = text("close", "关闭")
      let alt = UIButton(type: .custom)
      alt.setBackgroundImage(OneTapSkin.pill(t.fill, 52), for: .normal)
      alt.setBackgroundImage(OneTapSkin.pill(t.fill2, 52), for: .highlighted)
      alt.setTitle(other, for: .normal)
      alt.setTitleColor(t.label, for: .normal)
      alt.titleLabel?.font = .systemFont(ofSize: 17, weight: .medium)
      alt.tag = OneTapSkin.otherTag
      if let target = target, let action = action {
        close.addTarget(target, action: action, for: .touchUpInside)
        alt.addTarget(target, action: action, for: .touchUpInside)
      }
      for v in [grab, head, sub, close, alt] as [UIView] { page.addSubview(v) }
      self.parts = Parts(grab: grab, head: head, sub: sub, close: close, other: alt)
      self.logged = false
      // like every sheet of the app: pull it down to close
      page.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(OneTapSkin.pull(_:))))
    }
    set("customViewBlock", block(add))
    let place: @convention(block) (CGSize, CGRect, CGRect, CGRect, CGRect, CGRect, CGRect, CGRect, CGRect, CGRect) -> Void = {
      [weak self] _, content, _, _, _, slogan, number, login, _, privacy in
      guard let self = self, let p = self.parts else { return }
      let w = content.width
      // the SDK hands over the sheet itself; should a later SDK hand over the whole screen, measure from the sheet
      let whole = (p.grab.superview?.bounds.height ?? 0) > content.height + 1
      let x0 = whole ? content.minX : 0, y0 = whole ? content.minY : 0
      p.grab.frame = CGRect(x: x0 + (w - 36) / 2, y: y0 + 8, width: 36, height: 5)
      p.head.frame = CGRect(x: x0 + 16, y: y0 + 25, width: w - 16 - 60, height: 30)
      p.close.frame = CGRect(x: x0 + w - 16 - 37, y: y0 + 18, width: 44, height: 44) // a 30 pt disc in a 44 pt target
      p.sub.frame = CGRect(x: x0 + 16, y: y0 + ledeY, width: w - 32, height: ledeH)
      p.other.frame = CGRect(x: x0 + 16, y: y0 + otherY, width: w - 32, height: 52)
      if !self.logged {
        self.logged = true
        NSLog("qingban one-tap: sheet %@ page %@ number %@ slogan %@ login %@ privacy %@", NSCoder.string(for: content),
              NSCoder.string(for: p.grab.superview?.bounds ?? .zero), NSCoder.string(for: number), NSCoder.string(for: slogan),
              NSCoder.string(for: login), NSCoder.string(for: privacy))
      }
    }
    set("customViewLayoutBlock", block(place))
  }

  @objc private func pull(_ g: UIPanGestureRecognizer) {
    guard let page = g.view else { return }
    let down = max(0, g.translation(in: page.superview).y)
    switch g.state {
    case .changed:
      page.transform = CGAffineTransform(translationX: 0, y: down)
    case .ended where down > 110 || g.velocity(in: page.superview).y > 900:
      // the same as ✕: the plugin tells the app, which closes the page
      if let action = action, let close = parts?.close { _ = (target as? NSObject)?.perform(action, with: close) }
    case .ended, .cancelled, .failed:
      UIView.animate(withDuration: 0.32, delay: 0, usingSpringWithDamping: 0.86, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
        page.transform = .identity
      }
    default:
      break
    }
  }

  // ---- small pictures, drawn here so they fit every width and both light and dark ----
  private static func draw(_ w: CGFloat, _ h: CGFloat, _ body: @escaping (CGRect) -> Void) -> UIImage {
    UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { _ in body(CGRect(x: 0, y: 0, width: w, height: h)) }
  }

  /// A capsule that stretches to any width.
  private static func pill(_ color: UIColor, _ h: CGFloat) -> UIImage {
    draw(h + 2, h) { r in
      color.setFill()
      UIBezierPath(roundedRect: r, cornerRadius: h / 2).fill()
    }.resizableImage(withCapInsets: UIEdgeInsets(top: 0, left: h / 2, bottom: 0, right: h / 2), resizingMode: .stretch)
  }

  private static func flat(_ color: UIColor) -> UIImage {
    draw(8, 8) { r in
      color.setFill()
      UIRectFill(r)
    }.resizableImage(withCapInsets: .zero, resizingMode: .stretch)
  }

  private static func ring(_ color: UIColor) -> UIImage {
    draw(20, 20) { r in
      color.setStroke()
      let p = UIBezierPath(ovalIn: r.insetBy(dx: 0.75, dy: 0.75))
      p.lineWidth = 1.5
      p.stroke()
    }
  }

  private static func tick(_ disc: UIColor, _ mark: UIColor) -> UIImage {
    draw(20, 20) { r in
      disc.setFill()
      UIBezierPath(ovalIn: r).fill()
      mark.setStroke()
      let p = UIBezierPath()
      p.move(to: CGPoint(x: 5.6, y: 10.4))
      p.addLine(to: CGPoint(x: 8.7, y: 13.4))
      p.addLine(to: CGPoint(x: 14.4, y: 7))
      p.lineWidth = 2.2
      p.lineCapStyle = .round
      p.lineJoinStyle = .round
      p.stroke()
    }
  }

  private static func cross(_ disc: UIColor, _ mark: UIColor) -> UIImage {
    draw(30, 30) { r in
      disc.setFill()
      UIBezierPath(ovalIn: r).fill()
      mark.setStroke()
      let p = UIBezierPath()
      p.move(to: CGPoint(x: 10.2, y: 10.2))
      p.addLine(to: CGPoint(x: 19.8, y: 19.8))
      p.move(to: CGPoint(x: 19.8, y: 10.2))
      p.addLine(to: CGPoint(x: 10.2, y: 19.8))
      p.lineWidth = 2.2
      p.lineCapStyle = .round
      p.stroke()
    }
  }

  private static func chevron(_ mark: UIColor) -> UIImage {
    draw(24, 24) { _ in
      mark.setStroke()
      let p = UIBezierPath()
      p.move(to: CGPoint(x: 14.5, y: 5))
      p.addLine(to: CGPoint(x: 7.5, y: 12))
      p.addLine(to: CGPoint(x: 14.5, y: 19))
      p.lineWidth = 2.4
      p.lineCapStyle = .round
      p.lineJoinStyle = .round
      p.stroke()
    }
  }
}
