import UIKit

/// The line art drawn from a one-page PDF. It is tiled, so only the visible part is drawn, at the
/// resolution of the current zoom: the lines stay sharp however far the child zooms in.
final class VectorLineLayer: CATiledLayer {
    private let document: CGPDFDocument?
    private let page: CGPDFPage?
    private let pageBox: CGRect
    private let drawLock: NSLock

    /// Returning nil from a failable CATiledLayer init before super.init() crashes in CATiledLayerDestroy.
    /// Validate the PDF first, then construct with a non-failable initializer.
    static func make(url: URL) -> VectorLineLayer? {
        guard let doc = CGPDFDocument(url as CFURL), let page = doc.page(at: 1) else { return nil }
        let crop = page.getBoxRect(.cropBox)
        let box = crop.isEmpty ? page.getBoxRect(.mediaBox) : crop
        guard !box.isEmpty, box.width > 0, box.height > 0 else { return nil }
        return VectorLineLayer(document: doc, page: page, pageBox: box)
    }

    private init(document: CGPDFDocument, page: CGPDFPage, pageBox: CGRect) {
        self.document = document
        self.page = page
        self.pageBox = pageBox
        self.drawLock = NSLock()
        super.init()
        levelsOfDetail = 3
        levelsOfDetailBias = 2 // up to 4 times the sheet's own size (saves tile memory on 2 GB iPad)
        tileSize = CGSize(width: 512, height: 512)
    }

    override init(layer: Any) {
        let other = layer as? VectorLineLayer
        document = other?.document
        page = other?.page
        pageBox = other?.pageBox ?? .zero
        drawLock = other?.drawLock ?? NSLock()
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override class func fadeDuration() -> CFTimeInterval { 0 }

    /// Called on background threads, one tile at a time.
    override func draw(in ctx: CGContext) {
        let b = bounds
        guard let page, b.width > 0, b.height > 0, pageBox.width > 0, pageBox.height > 0 else { return }
        drawLock.lock()
        defer { drawLock.unlock() }
        ctx.saveGState()
        // PDF counts y from the bottom, the layer from the top.
        ctx.translateBy(x: 0, y: b.height)
        ctx.scaleBy(x: b.width / pageBox.width, y: -b.height / pageBox.height)
        ctx.translateBy(x: -pageBox.minX, y: -pageBox.minY)
        ctx.drawPDFPage(page)
        ctx.restoreGState()
    }
}
