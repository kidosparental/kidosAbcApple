//
//  ChildTypingActivityView.swift
//  abc
//
//  Created by Ansis Atteka on 10/12/25.
//  Refactored by Gemini on 10/16/25.
//
import SwiftUI
import SwiftData

// MARK: - Model
struct DraggableLetter: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var isPlaced: Bool = false
}

// MARK: - Preferences
struct DropZonePreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

// MARK: - Main View
struct ChildTypingActivityView: View {
    @Bindable var word: Word
    var finishCB: (Int) -> Void

    @Environment(\.verticalSizeClass) var verticalSizeClass

    // MARK: - State Properties
    @State private var allLetters: [DraggableLetter] = []
    @State private var slots: [DraggableLetter?] = []
    @State private var targetWord = ""
    
    // Stores the screen location (frame) of every slot
    @State private var dropZones: [Int: CGRect] = [:]

    // MARK: - View Body
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // This wrapper is crucial to define the coordinate space for the whole screen
                if verticalSizeClass == .compact {
                    landscapeLayout(size: geo.size)
                } else {
                    portraitLayout(size: geo.size)
                }
            }
            // Define coordinate space for dragging math on the OUTERMOST container
            // so it works regardless of layout changes
            .coordinateSpace(name: "GameArea")
            .onPreferenceChange(DropZonePreferenceKey.self) { preferences in
                self.dropZones = preferences
            }
            .onAppear(perform: setupGame)
        }
    }

    // MARK: - Layouts
    
    // 📱 Portrait: Everything stacked vertically
    func portraitLayout(size: CGSize) -> some View {
        VStack(spacing: 20) {
            KidosImage(data: $word.imageData)
                .aspectRatio(contentMode: .fit) // 1. Maintain the aspect ratio
                .frame(maxWidth: .infinity)     // 2. Try to fill width first
                .frame(maxHeight: size.height * 0.4) // 3. But stop growing if you hit 40% height
                .padding()

            Spacer()
            
            dropArea
            
            Spacer()
            
            dragArea
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // 📺 Landscape: Image Left, Interactive Elements Right
    func landscapeLayout(size: CGSize) -> some View {
        HStack(spacing: 20) {
            // Left: Image (Wrapped in a VStack with a Spacer to push it to the top)
            VStack {
                KidosImage(data: $word.imageData)
                    .frame(width: size.width * 0.45) // Take 45% of width
                    //.padding()
                Spacer()
            }
            
            // Right: Letters & Drop Zones (Centered vertically)
            VStack(spacing: 20) {
                Spacer()
                
                dropArea
                
                Spacer()
                
                dragArea
                
                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
        //.padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Child Views
    
    private var dropArea: some View {
        HStack(spacing: 10) {
            ForEach(0..<slots.count, id: \.self) { index in
                ZStack {
                    // The Visual Slot Background
                    SlotBackgroundView()
                        // Capture the frame of this slot
                        .background(GeometryReader { geo in
                            Color.clear.preference(
                                key: DropZonePreferenceKey.self,
                                value: [index: geo.frame(in: .named("GameArea"))]
                            )
                        })
                    
                    // If there is a letter here, show it and make it draggable
                    if let letter = slots[index] {
                        DraggableLetterItem(letter: letter) { dragLocation, droppedLetter in
                            handleDragEnd(letter: droppedLetter, location: dragLocation, originalSlotIndex: index)
                        }
                    }
                }
                .frame(width: 60, height: 60)
                .zIndex(1)
            }
        }
    }
    
    private var dragArea: some View {
        HStack(spacing: 10) {
            ForEach(allLetters) { letter in
                if !letter.isPlaced {
                    DraggableLetterItem(letter: letter) { dragLocation, droppedLetter in
                        handleDragEnd(letter: droppedLetter, location: dragLocation, originalSlotIndex: nil)
                    }
                    .zIndex(100)
                } else {
                    // Invisible placeholder to keep layout stable
                    Color.clear.frame(width: 60, height: 60)
                }
            }
        }
        .padding()
        .frame(height: 80)
        .background(
            RoundedRectangle(cornerRadius: 15)
                .fill(Color.gray.opacity(0.1))
        )
        .zIndex(10)
    }
    
    // MARK: - Game Logic
    
    private func setupGame() {
        targetWord = word.word.uppercased()
        allLetters = targetWord.map { DraggableLetter(text: String($0)) }.shuffled()
        slots = Array(repeating: nil, count: targetWord.count)
    }
    
    /// Core logic detecting where the finger was released
    private func handleDragEnd(letter: DraggableLetter, location: CGPoint, originalSlotIndex: Int?) {
        // Check if drop location is inside any slot rect
        if let targetIndex = dropZones.first(where: { $0.value.contains(location) })?.key {
            
            withAnimation(.spring()) {
                // 1. If moving from one slot to another, clear old slot
                if let oldIndex = originalSlotIndex {
                    slots[oldIndex] = nil
                }
                
                // 2. Find the master letter record
                if let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) {
                    
                    // 3. If target slot is occupied, bump existing letter back to pool
                    if let existingLetter = slots[targetIndex] {
                        if let existingIndex = allLetters.firstIndex(where: { $0.id == existingLetter.id }) {
                            allLetters[existingIndex].isPlaced = false
                        }
                    }
                    
                    // 4. Place new letter
                    slots[targetIndex] = allLetters[mainIndex]
                    allLetters[mainIndex].isPlaced = true
                }
            }
        } else {
            // Dropped in empty space
            withAnimation(.spring()) {
                if let oldIndex = originalSlotIndex {
                    slots[oldIndex] = nil
                    if let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) {
                        allLetters[mainIndex].isPlaced = false
                    }
                }
                // If dragged from pool and dropped in empty space, it snaps back automatically
            }
        }
        
        checkAnswer()
    }

    private func checkAnswer() {
        let currentWord = slots.compactMap { $0?.text }.joined()
        
        guard currentWord.count == targetWord.count else {
            return
        }

        withAnimation(.spring()) {
            if currentWord == targetWord {
                finishCB(100)
            } else {
                finishCB(0)
            }
        }
    }
}

// MARK: - Component Views

/// Wrapper for drag logic
struct DraggableLetterItem: View {
    let letter: DraggableLetter
    var onDragEnd: (CGPoint, DraggableLetter) -> Void

    @State private var offset: CGSize = .zero
    @State private var isDragging: Bool = false

    var body: some View {
        LetterView(letter: letter)
            .offset(offset)
            .scaleEffect(isDragging ? 1.0 : 1.0) // Slightly larger when dragging
            .shadow(radius: isDragging ? 10 : 3)
            .gesture(
                DragGesture(coordinateSpace: .named("GameArea"))
                    .onChanged { value in
                        isDragging = true
                        offset = value.translation
                    }
                    .onEnded { value in
                        isDragging = false
                        onDragEnd(value.location, letter)
                        offset = .zero
                    }
            )
    }
}

struct LetterView: View {
    let letter: DraggableLetter

    var body: some View {
        Text(letter.text)
            .font(.largeTitle)
            .fontWeight(.bold)
            .foregroundColor(.black)
            .frame(width: 60, height: 60)
            .background(Color.yellow)
            .cornerRadius(10)
            .shadow(radius: 1)
    }
}

struct SlotBackgroundView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(Color.brown, lineWidth: 2)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.brown.opacity(0.1)))
    }
}
