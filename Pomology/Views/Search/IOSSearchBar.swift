import SwiftUI

#if os(iOS)
	/// On narrow screens there is no navigation bar chrome, so the search bar sits in the top safe area bar instead of an
	/// empty navigation bar drawer.
	struct IOSSearchModifier: ViewModifier {
		@Binding var text: String
		@FocusState.Binding var isTyping: Bool
		let isWideWindow: Bool
		let showsTitle: Bool
		let onSubmit: () -> Void

		func body(content: Content) -> some View {
			if isWideWindow {
				content
					.searchable(text: $text, prompt: Text("Search"))
					.searchFocused($isTyping)
					.onSubmit(of: .search, onSubmit)
					.commandsSearchFocus()
					.navigationBarTitleDisplayMode(.inline)
					.safeAreaBar(edge: .top) {
						if showsTitle {
							PomologyTitle()
								.transition(.opacity)
						}
					}
					.animation(.smooth(duration: 0.25), value: showsTitle)
			} else {
				content
					.toolbarVisibility(.hidden, for: .navigationBar)
					.focusedSceneValue(\.searchFocus, $isTyping)
					.safeAreaBar(edge: .top) {
						VStack(spacing: 6) {
							if showsTitle {
								PomologyTitle()
									.transition(.opacity)
							}
							GlassSearchBar(text: $text, isTyping: $isTyping, onSubmit: onSubmit)
						}
						.animation(.smooth(duration: 0.25), value: showsTitle)
					}
					.animation(.smooth(duration: 0.25), value: showsTitle)
			}
		}
	}

	private struct GlassSearchBar: View {
		@Binding var text: String
		@FocusState.Binding var isTyping: Bool
		let onSubmit: () -> Void
		@ScaledMetric(relativeTo: .body) private var barHeight: CGFloat = 40

		private var isActive: Bool {
			isTyping || !text.isEmpty
		}

		var body: some View {
			GlassEffectContainer(spacing: 8) {
				HStack(alignment: .center, spacing: 8) {
					HStack(spacing: 6) {
						Image(systemName: "magnifyingglass")
							.foregroundStyle(.secondary)
						TextField("Search", text: $text)
							.focused($isTyping)
							.textInputAutocapitalization(.never)
							.autocorrectionDisabled()
							.submitLabel(.search)
							.onSubmit(onSubmit)
						if !text.isEmpty {
							Button {
								text = ""
							} label: {
								Image(systemName: "xmark.circle.fill")
									.foregroundStyle(.secondary)
							}
							.buttonStyle(.plain)
						}
					}
					.padding(.horizontal, 14)
					.frame(height: barHeight)
					.glassEffect(.regular.interactive(), in: .capsule)

					if isActive {
						Button {
							withAnimation(.smooth(duration: 0.25)) {
								text = ""
								isTyping = false
							}
						} label: {
							Image(systemName: "xmark")
								.font(.body.weight(.medium))
								.frame(width: barHeight, height: barHeight)
						}
						.buttonStyle(.plain)
						.glassEffect(.regular.interactive(), in: .circle)
						.accessibilityLabel("Cancel")
						.transition(.move(edge: .trailing).combined(with: .opacity))
					}
				}
			}
			.animation(.smooth(duration: 0.25), value: isActive)
			.padding(.horizontal, 16)
			.padding(.bottom, 8)
		}
	}
#endif
