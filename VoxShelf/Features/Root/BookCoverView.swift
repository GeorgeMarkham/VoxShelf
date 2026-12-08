//
//  BookCoverView.swift
//  VoxShelf
//
//  Created by George on 07/12/2026.
//

import SwiftUI

struct BookCoverView: View {
    let bookId: String
    let title: String
    var isThumbnail: Bool = false
    /// Portrait book ratio (~2:3 like Apple Books)
    var aspectRatio: CGFloat = 2 / 3
    var cornerRadius: CGFloat = 3.5

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private var placeholder: some View {
        let colors = Theme.coverColors(for: bookId)

        return GeometryReader { proxy in
            let shortestSide = min(proxy.size.width, proxy.size.height)
            let iconSize = max(16, shortestSide * 0.34)
            let horizontalPadding = max(6, proxy.size.width * 0.08)

            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: colors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Image(systemName: "waveform")
                    .font(.system(size: iconSize, weight: .bold))
                    .foregroundStyle(.white.opacity(0.14))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Text(title)
                    .font(isThumbnail ? .caption2.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(isThumbnail ? 3 : 4)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, horizontalPadding)
                    .padding(.vertical, max(6, proxy.size.height * 0.06))
            }
        }
    }

    private var artwork: some View {
        let url = CoverCache.shared.url(for: bookId, preferFull: !isThumbnail)

        return Group {
            if let url {
                AsyncImage(
                    url: url,
                    transaction: Transaction(animation: .easeIn(duration: 0.2))
                ) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
    }

    private var spineOverlay: some View {
        HStack(spacing: 0) {
            // Subtle binding crease along the left edge
            LinearGradient(
                colors: [
                    .black.opacity(0.32),
                    .black.opacity(0.10),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 8)

            Rectangle()
                .fill(.white.opacity(0.18))
                .frame(width: 0.75)

            Spacer(minLength: 0)
        }
    }

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                artwork
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .overlay(spineOverlay)
            .overlay {
                // Crisp outer edge like a printed cover
                shape
                    .strokeBorder(.black.opacity(0.22), lineWidth: 0.75)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(0.28), radius: 4, x: 0, y: 2)
            .accessibilityHidden(true)
    }
}
