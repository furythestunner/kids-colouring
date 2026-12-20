import UIKit

/// The line art drawn from a one-page PDF. It is tiled, so only the visible part is drawn, at the
/// resolution of the current zoom: the lines stay sharp however far the child zooms in.
final class VectorLineLayer: CATiledLayer {
    private let document: CGPDFDocument?
    private let page: CGPDFPage?
    private let drawLock = NSLock()

    init?(url: URL) {
        guard let doc = CGPDFDocument(url as CFURL), let page = doc.page(at: 1) else { return nil }
        self.document = doc
        self.page = page
        super.init()
        levelsOfDetail = 3
        levelsOfDetailBias = 2 // up to 4 times the sheet's own size (saves tile memory on 2 GB iPad)
        tileSize = CGSize(width: 512, height: 512)
    }

    override init(layer: Any) {
        let other = layer as? VectorLineLayer
        document = other?.document
        page = other?.page
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override class func fadeDuration() -> CFTimeInterval { 0 }

    /// Called on background threads, one tile at a time.
    override func draw(in ctx: CGContext) {
        guard let page, bounds.width > 0, bounds.height > 0 else { return }
        let crop = page.getBoxRect(.cropBox)
        let box = crop.isEmpty ? page.getBoxRect(.mediaBox) : crop
        guard !box.isEmpty, box.width > 0, box.height > 0 else { return }
        drawLock.lock()
        defer { drawLock.unlock() }
        ctx.saveGState()
        // PDF counts y from the bottom, the layer from the top.
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: bounds.width / box.width, y: -bounds.height / box.height)
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ctx.drawPDFPage(page)
        ctx.restoreGState()
    }
}
