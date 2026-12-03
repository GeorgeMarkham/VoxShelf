import Foundation
import Observation

@MainActor @Observable
final class BookDetailViewModel {
    let book: Book
    private(set) var detail: BookDetail?
    private(set) var isLoading: Bool = false
    private(set) var errorMessage: String?

    @ObservationIgnored private let catalog: CatalogService

    init(book: Book, catalog: CatalogService) {
        self.book = book
        self.catalog = catalog
    }

    func load() async {
        guard detail == nil else { return }
        isLoading = true
        errorMessage = nil
        do {
            detail = try await catalog.details(for: book.id)
        } catch {
            if Task.isCancelled || error is CancellationError {
                isLoading = false
                return
            }
            errorMessage = "We couldn't load this audiobook. Check your connection and try again."
        }
        isLoading = false
    }
}
