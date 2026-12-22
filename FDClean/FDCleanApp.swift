import SwiftUI

enum NavigationRoute: Hashable {
    case category(CleanCategory)
    case quickSwipe
    case settings
}

@main
struct FDCleanApp: App {
    @StateObject private var viewModel = MainViewModel()

    var body: some Scene {
        WindowGroup {
            RootContainerView(viewModel: viewModel)
                .preferredColorScheme(.dark)
        }
    }
}

private struct RootContainerView: View {
    @ObservedObject var viewModel: MainViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var path: [NavigationRoute] = []

    var body: some View {
        ZStack(alignment: .bottom) {
            if !viewModel.hasLibraryAccess {
                PermissionView(
                    permissionState: viewModel.permissionState,
                    isRequesting: viewModel.isRequestingPermission,
                    onRequestPermission: viewModel.requestPhotoPermission
                )
            } else {
                NavigationStack(path: $path) {
                    DashboardView(
                        viewModel: viewModel,
                        onOpenCategory: { cat in
                            path.append(.category(cat))
                        },
                        onOpenQuickSwipe: {
                            if viewModel.prepareQuickSwipe(category: nil) {
                                path.append(.quickSwipe)
                            }
                        },
                        onOpenSettings: {
                            path.append(.settings)
                        }
                    )
                    .navigationDestination(for: NavigationRoute.self) { route in
                        switch route {
                        case .category(let cat):
                            CategoryReviewView(
                                category: cat,
                                viewModel: viewModel,
                                onOpenQuickSwipe: {
                                    if viewModel.prepareQuickSwipe(category: cat) {
                                        path.append(.quickSwipe)
                                    }
                                }
                            )
                        case .quickSwipe:
                            QuickSwipeView(viewModel: viewModel)
                        case .settings:
                            SettingsView(viewModel: viewModel)
                        }
                    }
                }
            }

            // Floating toast message
            if let message = viewModel.toastMessage {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(FDTheme.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(FDTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.toastMessage)
        .onAppear {
            viewModel.refreshPermissionStatus()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                viewModel.refreshPermissionStatus()
            }
        }
        .fullScreenCover(item: $viewModel.previewPhoto) { photo in
            FullscreenPhotoViewer(
                analyzedPhoto: photo,
                isSelected: viewModel.selectedPhotoIds.contains(photo.id),
                isBestShot: viewModel.bestShotIds.contains(photo.id),
                onToggleSelect: { viewModel.toggleSelection(photo.id) },
                onDismiss: { viewModel.previewPhoto = nil }
            )
        }
        .sheet(
            isPresented: Binding(
                get: { viewModel.pendingConfirmationPhotos != nil },
                set: { if !$0 { viewModel.pendingConfirmationPhotos = nil } }
            )
        ) {
            if let photos = viewModel.pendingConfirmationPhotos {
                SafeTrashConfirmationSheet(
                    photos: photos,
                    onConfirm: viewModel.confirmMoveToRecentlyDeleted,
                    onCancel: { viewModel.pendingConfirmationPhotos = nil }
                )
            }
        }
        .sheet(item: $viewModel.cleanupSummary) { summary in
            CleanupSummarySheet(summary: summary) {
                viewModel.cleanupSummary = nil
            }
        }
    }
}
