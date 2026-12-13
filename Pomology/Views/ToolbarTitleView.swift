//
//  ToolbarTitleView.swift
//  Pomology
//
//  Created by Adon Omeri on 13/12/2026.
//

import SwiftUI

extension View {
	func toolbarTitleView(_ title: String, _ symbol: String = "") -> some View {
		modifier(ToolbarTitleViewModifier(title: title, symbol: symbol))
	}
}

private struct ToolbarTitleViewModifier: ViewModifier {
	let title: String
	let symbol: String

	func body(content: Content) -> some View {
		content
		#if os(iOS)
			.navigationTitle(title)
			.navigationBarTitleDisplayMode(.inline)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.toolbar {
				ToolbarItem(placement: .title) {
					Label {
						Text(title)
					} icon: {
						if symbol.isEmpty {
							EmptyView()
						} else {
							Image(systemName: symbol)
						}
					}
					.labelStyle(.titleAndIcon)
				}
			}
		#endif // os(iOS)
	}
}
