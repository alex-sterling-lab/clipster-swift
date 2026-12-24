import Foundation

final class SameOriginDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(Self.redirect(request, original: task.originalRequest))
    }
    static func redirect(_ request: URLRequest, original: URLRequest?) -> URLRequest? {
        guard let url = request.url, url.scheme == "https", url.host == RequestFactory.baseURL.host,
              url.port == RequestFactory.baseURL.port, url.standardized.path.hasPrefix(RequestFactory.baseURL.path) else { return nil }
        var next = request
        next.setValue(original?.value(forHTTPHeaderField: "X-Token"), forHTTPHeaderField: "X-Token")
        next.setValue(original?.value(forHTTPHeaderField: "X-App-Lang"), forHTTPHeaderField: "X-App-Lang")
        return next
    }
}
