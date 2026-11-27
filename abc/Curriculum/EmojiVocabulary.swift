//
//  EmojiVocabulary.swift
//  abc
//
//  Curated word → emoji pairs that extend picture coverage beyond the
//  bundled asset catalog. A picture stored as "emoji:🦊" renders the emoji
//  in the same rounded frame as a real asset (see KidosImage).
//

import Foundation

enum EmojiVocabulary {
    /// Prefix marking a "picture" that is really an emoji character.
    static let sentinelPrefix = "emoji:"

    /// Returns the picture value ("emoji:🦊") for a word, if we have one.
    static func picture(for word: String) -> String? {
        pairs[word.lowercased()].map { sentinelPrefix + $0 }
    }

    /// Extracts the emoji from a sentinel picture value, or nil if the value
    /// is a regular asset name.
    static func emoji(fromPicture picture: String) -> String? {
        guard picture.hasPrefix(sentinelPrefix) else { return nil }
        return String(picture.dropFirst(sentinelPrefix.count))
    }

    /// Kid-recognizable English words with an unambiguous emoji picture.
    /// Words that already ship as catalog assets are fine here too — the
    /// generator prefers the real asset and falls back to the emoji.
    static let pairs: [String: String] = [
        // Animals
        "fox": "🦊", "owl": "🦉", "bat": "🦇", "bear": "🐻", "wolf": "🐺",
        "deer": "🦌", "seal": "🦭", "crab": "🦀", "snail": "🐌", "snake": "🐍",
        "whale": "🐳", "squid": "🦑", "turtle": "🐢", "rabbit": "🐰",
        "monkey": "🐵", "chick": "🐤", "swan": "🦢", "eagle": "🦅",
        "parrot": "🦜", "goat": "🐐", "cow": "🐮", "fish": "🐟", "ant": "🐜",
        "ladybug": "🐞", "spider": "🕷️", "bunny": "🐇", "goose": "🪿",
        "otter": "🦦", "sloth": "🦥", "skunk": "🦨", "bison": "🦬",
        "moose": "🫎", "dodo": "🦤", "worm": "🪱", "jellyfish": "🪼",

        // Food & drink
        "taco": "🌮", "fries": "🍟", "mango": "🥭", "cherry": "🍒",
        "orange": "🍊", "coconut": "🥥", "avocado": "🥑", "hotdog": "🌭",
        "bacon": "🥓", "salad": "🥗", "pretzel": "🥨", "waffle": "🧇",
        "bagel": "🥯", "butter": "🧈", "cheese": "🧀", "honey": "🍯",
        "icecream": "🍦", "lollipop": "🍭", "popsicle": "🍧", "pie": "🥧",
        "soup": "🍲", "rice": "🍚", "noodle": "🍜", "olive": "🫒",
        "pepper": "🫑", "garlic": "🧄", "broccoli": "🥦", "mushroom": "🍄",

        // Things
        "key": "🔑", "lock": "🔒", "balloon": "🎈", "gift": "🎁",
        "crown": "👑", "ring": "💍", "watch": "⌚", "phone": "📱",
        "camera": "📷", "candle": "🕯️", "broom": "🧹", "soap": "🧼",
        "magnet": "🧲", "ladder": "🪜", "tent": "⛺", "robot": "🤖",
        "ghost": "👻", "alien": "👽", "basket": "🧺", "thread": "🧵",
        "mirror": "🪞", "window": "🪟", "chain": "⛓️", "coin": "🪙",
        "bubble": "🫧", "anchor": "⚓", "compass": "🧭", "hammer": "🔨",

        // Nature & sky
        "comet": "☄️", "volcano": "🌋", "wave": "🌊", "cactus": "🌵",
        "shell": "🐚", "feather": "🪶", "tulip": "🌷", "clover": "🍀",
        "maple": "🍁", "seed": "🌱", "nest": "🪺", "island": "🏝️",

        // Vehicles & places
        "tractor": "🚜", "sled": "🛷", "scooter": "🛴", "van": "🚐",
        "castle": "🏰", "circus": "🎪", "ferris": "🎡", "bridge": "🌉",

        // Body & people
        "tooth": "🦷", "brain": "🧠", "heart": "❤️", "muscle": "💪",

        // Clothes & play
        "cap": "🧢", "jeans": "👖", "mitten": "🧤", "golf": "⛳",
        "dart": "🎯", "medal": "🏅", "trophy": "🏆", "dice": "🎲",
        "yoyo": "🪀", "puzzle": "🧩", "magic": "🪄", "slide": "🛝",

        // Counting & shapes — gives "math"-flavored themes real words.
        "one": "1️⃣", "two": "2️⃣", "three": "3️⃣", "four": "4️⃣",
        "five": "5️⃣", "six": "6️⃣", "seven": "7️⃣", "eight": "8️⃣",
        "nine": "9️⃣", "ten": "🔟", "zero": "0️⃣",
        "circle": "🔵", "square": "🟦", "diamond": "💎",

        // Space & science
        "planet": "🪐", "earth": "🌍", "tornado": "🌪️"
    ]
}
