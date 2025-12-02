//
//  KidosImage.swift
//  abc
//
//  Created by Ansis Atteka on 10/13/25.
//

import SwiftUI

struct KidosImage: View {
    @Binding var data: Data?

    var body: some View {
        if let data = data {
#if canImport(UIKit)
            Image(uiImage: UIImage(data: data)!)
                .resizable()
                .scaledToFit()
            
#elseif canImport(AppKit)
            Image(nsImage: NSImage(data: data)!)
                .resizable()
                .scaledToFit()
                .frame(minHeight: 300, maxHeight: 300)
#endif
        } else {
            Image(systemName: "photo")
                .resizable()
                .scaledToFit()
        }
    }
}


