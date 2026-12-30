import SwiftUI

/// 轻量异步头像加载（内存缓存）
struct AsyncImageView: View {
    let url: URL?
    var size: CGFloat = 56

    @StateObject private var loader = ImageLoader()

    var body: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(Color(.systemGray5))
            .frame(width: size, height: size)
            .overlay {
                if let image = loader.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .onAppear { loader.load(url) }
    }
}

private final class ImageLoader: ObservableObject {
    @Published var image: UIImage?
    private static let cache = NSCache<NSURL, UIImage>()
    private var task: URLSessionDataTask?

    func load(_ url: URL?) {
        guard let url else { return }
        if let cached = Self.cache.object(forKey: url as NSURL) {
            image = cached
            return
        }
        task?.cancel()
        task = URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data, let uiImage = UIImage(data: data) else { return }
            Self.cache.setObject(uiImage, forKey: url as NSURL)
            DispatchQueue.main.async { self.image = uiImage }
        }
        task?.resume()
    }
}
