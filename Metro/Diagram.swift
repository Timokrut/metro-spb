import SwiftUI
import UIKit

enum Palette {
  static func rgb(_ value: Int) -> UIColor {
    UIColor(
      red: CGFloat(value >> 16) / 255, green: CGFloat((value >> 8) & 255) / 255,
      blue: CGFloat(value & 255) / 255, alpha: 1)
  }
  static func adaptive(_ light: Int, _ dark: Int) -> UIColor {
    UIColor { rgb($0.userInterfaceStyle == .dark ? dark : light) }
  }
  static let paper = adaptive(0xF6F7F9, 0x171A21)
  static let ink = adaptive(0x202632, 0xF3F5FB)
  static let water = adaptive(0xD9EAF9, 0x223447)
  static let lines = [
    ink, adaptive(0xEE4146, 0xFF595F), adaptive(0x1674E9, 0x4D9AFF),
    adaptive(0x04AD75, 0x21CE92), adaptive(0xFA8A17, 0xFF9E32),
    adaptive(0x914AD9, 0xB477FA), adaptive(0x98583C, 0xC98D6E),
  ]
}

enum Selection {
  case details, from, to, favorite
}

struct Diagram: UIViewRepresentable {
  let path: [Int]
  let destinationOnly: Bool
  let favorites: Set<Int>
  let closed: Set<Int>
  @Binding var highlighted: Int?
  let focus: Int
  let action: (Int, Selection) -> Void

  func makeUIView(context: Context) -> MapScroll { MapScroll() }
  func updateUIView(_ view: MapScroll, context: Context) {
    view.map.action = action
    view.map.highlighted = highlighted
    view.map.onHold = { highlighted = $0 }
    if view.map.path != path || view.map.destinationOnly != destinationOnly
      || view.map.favorites != favorites || view.map.closed != closed
    {
      view.map.favorites = favorites
      view.map.closed = closed
      view.map.destinationOnly = destinationOnly
      view.map.path = path
      view.map.setNeedsDisplay()
    }
    if view.focus != focus {
      view.focus = focus
      view.reframe(animated: true)
    }
  }
}

final class MapScroll: UIScrollView, UIScrollViewDelegate {
  let map = MapView(frame: CGRect(x: 0, y: 0, width: 1300, height: 1300))
  var focus = 0
  private var lastSize = CGSize.zero
  init() {
    super.init(frame: .zero)
    backgroundColor = Palette.paper
    showsHorizontalScrollIndicator = false
    showsVerticalScrollIndicator = false
    contentInsetAdjustmentBehavior = .never
    maximumZoomScale = 2.4
    delegate = self
    addSubview(map)
    contentSize = map.bounds.size
    let tap = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
    tap.numberOfTapsRequired = 2
    addGestureRecognizer(tap)
    map.single.require(toFail: tap)
  }
  required init?(coder: NSCoder) { fatalError() }
  func viewForZooming(in scrollView: UIScrollView) -> UIView? { map }
  override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.width > 0, lastSize != bounds.size else { return }
    lastSize = bounds.size
    minimumZoomScale = min(
      (bounds.width - 20) / map.bounds.width, (bounds.height - 200) / map.bounds.height)
    contentInset = UIEdgeInsets(
      top: bounds.height * 0.38, left: bounds.width / 2,
      bottom: bounds.height * 0.62, right: bounds.width / 2)
    reframe(animated: false)
  }
  func reframe(animated: Bool) {
    guard bounds.width > 0 else { return }
    let active = map.path.map(Network.station)
    var center = CGPoint(x: 490, y: 577)
    var scale = min(1.08, bounds.width / 497)
    if !active.isEmpty {
      let box = active.reduce(CGRect.null) { $0.union(CGRect(origin: $1.point, size: .zero)) }
      center = CGPoint(x: box.midX, y: box.midY)
      scale = min(
        1.15, (bounds.width - 98) / max(box.width, 1),
        max(bounds.height - 425, 150) / max(box.height, 1))
    }
    if active.isEmpty && focus % 2 == 1 {
      center = CGPoint(x: 650, y: 640)
      scale = minimumZoomScale
    }
    let z = max(minimumZoomScale, scale)
    center.y += (active.count > 1 ? 76 : 34) / z
    let size = CGSize(width: bounds.width / z, height: bounds.height / z)
    zoom(
      to: CGRect(
        x: center.x - size.width / 2, y: center.y - size.height / 2,
        width: size.width, height: size.height), animated: animated)
  }
  @objc func doubleTap(_ tap: UITapGestureRecognizer) {
    let p = tap.location(in: map)
    let z = zoomScale >= 2.1 ? 0.96 : min(zoomScale * 1.65, maximumZoomScale)
    let w = bounds.width / z
    let h = bounds.height / z
    zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
  }
}

final class MapView: UIView {
  var path: [Int] = []
  var destinationOnly = false
  var favorites = Set<Int>()
  var closed = Set<Int>()
  var action: ((Int, Selection) -> Void)?
  lazy var single = UITapGestureRecognizer(target: self, action: #selector(tap(_:)))
  var onHold: ((Int?) -> Void)?
  private let halo = UIView()
  var highlighted: Int? {
    didSet {
      guard oldValue != highlighted else { return }
      halo.layer.removeAllAnimations()
      guard let highlighted else {
        halo.isHidden = true
        return
      }
      let station = Network.station(highlighted)
      let color = Palette.lines[station.line]
      halo.center = station.point
      halo.backgroundColor = color.withAlphaComponent(0.16)
      halo.layer.borderColor = color.cgColor
      halo.isHidden = false
      if !UIAccessibility.isReduceMotionEnabled {
        let pop = CABasicAnimation(keyPath: "transform.scale")
        pop.fromValue = 0.55
        pop.toValue = 1
        pop.duration = 0.16
        pop.timingFunction = CAMediaTimingFunction(name: .easeOut)
        halo.layer.add(pop, forKey: "select")
      }
    }
  }
  private var labels: [Int: CGRect] = [:]

  override init(frame: CGRect) {
    super.init(frame: frame)
    isOpaque = false
    contentScaleFactor = 3
    addGestureRecognizer(single)
    halo.bounds = CGRect(x: 0, y: 0, width: 32, height: 32)
    halo.layer.cornerRadius = 16
    halo.layer.borderWidth = 2
    halo.isUserInteractionEnabled = false
    halo.isHidden = true
    addSubview(halo)
    let hold = UILongPressGestureRecognizer(target: self, action: #selector(holdStation(_:)))
    hold.minimumPressDuration = 0.34
    hold.allowableMovement = 9
    addGestureRecognizer(hold)
    single.require(toFail: hold)
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (view: MapView, _: UITraitCollection) in
      view.setNeedsDisplay()
    }
  }
  required init?(coder: NSCoder) { fatalError() }
  private func nearest(_ p: CGPoint) -> Int? {
    func distance(_ s: Station) -> CGFloat { hypot(p.x - s.x, p.y - s.y) }
    if let nearest = Network.stations.min(by: { distance($0) < distance($1) }),
      distance(nearest) < 17
    {
      return nearest.id
    }
    return labels.first(where: { $0.value.insetBy(dx: -4, dy: -6).contains(p) })?.key
  }
  @objc private func tap(_ gesture: UITapGestureRecognizer) {
    let id = nearest(gesture.location(in: self))
    onHold?(nil)
    if let id { action?(id, .details) }
  }

  override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard gestureRecognizer is UILongPressGestureRecognizer else { return true }
    return nearest(gestureRecognizer.location(in: self)) != nil
  }

  @objc private func holdStation(_ gesture: UILongPressGestureRecognizer) {
    guard gesture.state == .began, let id = nearest(gesture.location(in: self)) else { return }
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    onHold?(id)
  }

  private func stroke(
    _ points: [CGPoint], _ width: CGFloat, _ color: UIColor, _ radius: CGFloat = 16
  ) {
    let line = UIBezierPath()
    line.move(to: points[0])
    for i in 1..<(points.count - 1) {
      let p = points[i]
      func edge(_ q: CGPoint) -> CGPoint {
        let f = min(0.48, radius / max(1, hypot(q.x - p.x, q.y - p.y)))
        return CGPoint(x: p.x + (q.x - p.x) * f, y: p.y + (q.y - p.y) * f)
      }
      line.addLine(to: edge(points[i - 1]))
      line.addQuadCurve(to: edge(points[i + 1]), controlPoint: p)
    }
    line.addLine(to: points.last!)
    line.lineCapStyle = .round
    line.lineWidth = width
    color.setStroke()
    line.stroke()
  }

  private func waterways() {
    // The shoreline and islands are drawn in the same coordinates as the rails.
    // Keep the gulf continuous beyond the left edge while panning.
    let gulf = UIBezierPath()
    gulf.move(to: CGPoint(x: -900, y: 263))
    func coast(_ x: CGFloat, _ y: CGFloat, _ cx: CGFloat, _ cy: CGFloat) {
      gulf.addQuadCurve(to: CGPoint(x: x, y: y), controlPoint: CGPoint(x: cx, y: cy))
    }
    coast(65, 263, 12, 263)
    coast(58, 309, 38, 286)
    coast(100, 357, 69, 350)
    coast(49, 395, 53, 369)
    coast(42, 497, 31, 453)
    coast(145, 555, 48, 547)
    coast(183, 578, 174, 563)
    coast(124, 690, 178, 620)
    coast(55, 857, 64, 795)
    coast(15, 998, 36, 962)
    coast(-50, 1230, -14, 1074)
    gulf.addLine(to: CGPoint(x: -900, y: 1600))
    gulf.close()
    Palette.water.setFill()
    gulf.fill()

    func river(_ width: CGFloat, _ coords: [CGFloat]) {
      stroke(
        stride(from: 0, to: coords.count, by: 2).map { CGPoint(x: coords[$0], y: coords[$0 + 1]) },
        width, Palette.water, 50)
    }
    // Neva, then Bolshaya Neva to the south of Vasilyevsky Island.
    river(
      24,
      [
        1260, 1450, 946, 1060, 906, 932, 906, 659, 874, 553, 918, 460,
        918, 388, 615, 388, 508, 431, 394, 431, 270, 555, 140, 555,
      ])
    // Malaya Neva, Smolenka and the branches around the northern islands.
    river(14, [365, 460, 259, 424, 175, 365, 48, 365])
    river(5, [208, 388, 152, 429, 84, 429, 30, 459])
    river(16, [615, 388, 530, 264, 348, 264, 298, 276, 34, 276])
    river(10, [525, 264, 493, 241, 320, 241, 286, 253, 159, 253, 99, 272])
    river(10, [372, 264, 305, 321, 125, 333, 56, 328])
    river(5, [551, 295, 462, 337, 305, 321])
    river(8, [526, 424, 423, 384, 317, 384, 270, 341, 177, 332])
    river(5, [293, 439, 338, 393, 423, 384])
    // Fontanka, Moika, Griboyedov and Obvodny canals.
    river(6, [555, 412, 556, 530, 516, 612, 373, 750, 275, 775, 76, 775])
    river(4, [555, 455, 495, 449, 342, 548, 250, 603, 173, 591])
    river(4, [517, 453, 516, 490, 310, 666, 200, 666, 130, 772])
    river(6, [58, 867, 322, 867, 472, 804, 685, 804, 911, 695])
  }
  override func draw(_ rect: CGRect) {
    guard let ctx = UIGraphicsGetCurrentContext() else { return }
    waterways()
    let selected = Set(path)
    let dim = path.count > 1
    func circle(_ p: CGPoint, _ r: CGFloat, _ color: UIColor) {
      color.setFill()
      ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    for line in Network.lines {
      let tint = Palette.lines[line[0].line]
      var track: [CGPoint] = []
      for s in line {
        for i in stride(from: 0, to: s.via.count, by: 2) {
          track.append(CGPoint(x: s.via[i], y: s.via[i + 1]))
        }
        track.append(s.point)
      }
      stroke(track, 7.5, tint.withAlphaComponent(dim ? 0.19 : 1))
    }
    for (a, b) in zip(path, path.dropFirst()) where a / 100 == b / 100 {
      let s = Network.station(max(a, b))
      var points = [Network.station(min(a, b)).point]
      for i in stride(from: 0, to: s.via.count, by: 2) {
        points.append(CGPoint(x: s.via[i], y: s.via[i + 1]))
      }
      stroke(points + [s.point], 9, Palette.lines[s.line])
    }
    for hub in Network.hubs {
      let points = hub.map { Network.station($0).point }
      ctx.setAlpha(dim && selected.isDisjoint(with: hub) ? 0.28 : 1)
      for (p, q) in zip(points, points.dropFirst() + [points[0]]) {
        stroke([p, q], 18, Palette.ink)
      }
      if points.count > 2 {
        let fill = UIBezierPath()
        fill.move(to: points[0])
        for point in points.dropFirst() { fill.addLine(to: point) }
        Palette.paper.setFill()
        fill.fill()
      }
      for (p, q) in zip(points, points.dropFirst() + [points[0]]) {
        stroke([p, q], 14, Palette.paper)
      }
      ctx.setAlpha(1)
    }
    labels.removeAll()
    for s in Network.stations {
      let hub = !Network.connections(s.id).isEmpty
      let active =
        selected.contains(s.id)
        || ((s.id == 113 || s.id == 307) && !selected.isDisjoint(with: Network.connections(s.id)))
      let terminal = s.id % 100 == 1 || s == Network.lines[s.line - 1].last
      let color = Palette.lines[s.line]
      ctx.setAlpha(dim && !active ? 0.32 : 1)
      if hub {
        circle(s.point, 7, Palette.paper)
        circle(s.point, 5.5, color)
      } else {
        circle(s.point, terminal ? 11 : 7, color)
        if terminal {
          let n = String(s.line) as NSString
          n.draw(
            at: CGPoint(x: s.x - 3.9, y: s.y - 8),
            withAttributes: [
              .font: UIFont.systemFont(ofSize: 13, weight: .bold), .foregroundColor: UIColor.white,
            ])
        } else {
          circle(s.point, 3.85, Palette.paper)
        }
      }
      if closed.contains(s.id) {
        circle(s.point, 9, Palette.paper)
        UIImage(systemName: "xmark.circle.fill")?.withTintColor(
          .systemGray, renderingMode: .alwaysOriginal
        ).draw(in: CGRect(x: s.x - 9, y: s.y - 9, width: 18, height: 18))
      }
      if favorites.contains(s.id) {
        UIImage(systemName: "star.fill")?.withTintColor(
          .systemYellow, renderingMode: .alwaysOriginal
        )
        .draw(in: CGRect(x: s.x - 17, y: s.y - 19, width: 14, height: 14))
      }
      if s.id != 211 && s.id != 405 {
        let name = s.name as NSString
        let font = UIFont.systemFont(
          ofSize: 14.5, weight: hub || terminal || active ? .semibold : .medium)
        let size = name.size(withAttributes: [.font: font])
        let box = CGRect(
          x: s.x + s.dx - (s.dx < 0 ? size.width : 0), y: s.y + s.dy - size.height / 2,
          width: ceil(size.width) + 1, height: ceil(size.height) + 1)
        labels[s.id] = box
        if Network.underlined.contains(s.id) {
          let y = box.maxY + 1
          stroke([CGPoint(x: box.minX + 1, y: y), CGPoint(x: box.maxX - 2, y: y)], 2.35, color)
        }
        name.draw(
          in: box, withAttributes: [.font: font, .strokeColor: Palette.paper, .strokeWidth: 24])
        name.draw(in: box, withAttributes: [.font: font, .foregroundColor: Palette.ink])
      }
      ctx.setAlpha(1)
    }
    for (idx, id) in [
      destinationOnly ? nil : path.first, path.count > 1 || destinationOnly ? path.last : nil,
    ].enumerated() {
      guard let id else { continue }
      let s = Network.station(id)
      circle(s.point, 14, Palette.paper)
      circle(s.point, 12, idx == 0 ? .systemBlue : .systemRed)
      ((idx == 0 ? "А" : "Б") as NSString).draw(
        at: CGPoint(x: s.x - 5, y: s.y - 8.5),
        withAttributes: [
          .font: UIFont.systemFont(ofSize: 14, weight: .bold), .foregroundColor: UIColor.white,
        ])
    }
  }
}
