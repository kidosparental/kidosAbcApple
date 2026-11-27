//
//  Words.swift
//  abc
//
//  Created by Ansis Atteka on 12/2/25.
//

import Foundation

// Common language codes for speech synthesis
let supportedLanguages: [(code: String, name: String)] = [
    ("en-US", "English (US)"),
    ("en-GB", "English (UK)"),
    ("lv-LV", "Latvian"),
    ("es-ES", "Spanish (Spain)"),
    ("es-MX", "Spanish (Mexico)"),
    ("fr-FR", "French (France)"),
    ("de-DE", "German"),
    ("it-IT", "Italian"),
    ("pt-BR", "Portuguese (Brazil)"),
    ("pt-PT", "Portuguese (Portugal)"),
    ("ru-RU", "Russian"),
    ("ja-JP", "Japanese"),
    ("zh-CN", "Chinese (Simplified)"),
    ("zh-TW", "Chinese (Traditional)"),
    ("ko-KR", "Korean"),
    ("ar-SA", "Arabic"),
    ("hi-IN", "Hindi"),
    ("nl-NL", "Dutch"),
    ("pl-PL", "Polish"),
    ("sv-SE", "Swedish"),
    ("da-DK", "Danish"),
    ("no-NO", "Norwegian"),
    ("fi-FI", "Finnish"),
]

// MARK: - Models
struct WordItem: Identifiable {
    let id = UUID()
    let display: String // The word the user types (localized)
    let asset: String   // The image filename in Assets.xcassets (English)
}

struct TypingLevel: Identifiable {
    let id: Int
    let title: String
    let words: [WordItem]
}

// MARK: - Curriculum Data
let typingCurricula: [String: [TypingLevel]] = [
    
    "en-US": [
        TypingLevel(id: 1, title: "Tiny Trios", words: [
            WordItem(display: "cat", asset: "cat"),
            WordItem(display: "dog", asset: "dog"),
            WordItem(display: "bus", asset: "bus"),
            WordItem(display: "cup", asset: "cup"),
            WordItem(display: "pig", asset: "pig"),
            WordItem(display: "hat", asset: "hat"),
            WordItem(display: "sun", asset: "sun"),
            WordItem(display: "box", asset: "box"),
            WordItem(display: "net", asset: "net"),
            WordItem(display: "map", asset: "map")
        ]),
        TypingLevel(id: 2, title: "Body Basics", words: [
            WordItem(display: "eye", asset: "eye"),
            WordItem(display: "ear", asset: "ear"),
            WordItem(display: "leg", asset: "leg"),
            WordItem(display: "arm", asset: "arm"),
            WordItem(display: "nose", asset: "nose"),
            WordItem(display: "hand", asset: "hand"),
            WordItem(display: "foot", asset: "foot"),
            WordItem(display: "face", asset: "face"),
            WordItem(display: "lip", asset: "lip"),
            WordItem(display: "toe", asset: "toe")
        ]),
        TypingLevel(id: 3, title: "Four Letter Fun", words: [
            WordItem(display: "ball", asset: "ball"),
            WordItem(display: "book", asset: "book"),
            WordItem(display: "door", asset: "door"),
            WordItem(display: "kite", asset: "kite"),
            WordItem(display: "milk", asset: "milk"),
            WordItem(display: "baby", asset: "baby"),
            WordItem(display: "bird", asset: "bird"),
            WordItem(display: "lion", asset: "lion"),
            WordItem(display: "duck", asset: "duck"),
            WordItem(display: "lamp", asset: "lamp")
        ]),
        TypingLevel(id: 4, title: "Silent E Surprise", words: [
            WordItem(display: "cake", asset: "cake"),
            WordItem(display: "bike", asset: "bike"),
            WordItem(display: "bone", asset: "bone"),
            WordItem(display: "rose", asset: "rose"),
            WordItem(display: "gate", asset: "gate"),
            WordItem(display: "kite", asset: "kite"),
            WordItem(display: "cube", asset: "cube"),
            WordItem(display: "tape", asset: "tape"),
            WordItem(display: "vase", asset: "vase"),
            WordItem(display: "fire", asset: "fire")
        ]),
        TypingLevel(id: 5, title: "Double Trouble", words: [
            WordItem(display: "tree", asset: "tree"),
            WordItem(display: "moon", asset: "moon"),
            WordItem(display: "bell", asset: "bell"),
            WordItem(display: "egg", asset: "egg"),
            WordItem(display: "spoon", asset: "spoon"),
            WordItem(display: "boot", asset: "boot"),
            WordItem(display: "bee", asset: "bee"),
            WordItem(display: "doll", asset: "doll"),
            WordItem(display: "glass", asset: "glass"),
            WordItem(display: "grass", asset: "grass")
        ]),
        TypingLevel(id: 6, title: "The Great Outdoors", words: [
            WordItem(display: "star", asset: "star"),
            WordItem(display: "cloud", asset: "cloud"),
            WordItem(display: "frog", asset: "frog"),
            WordItem(display: "snow", asset: "snow"),
            WordItem(display: "rain", asset: "rain"),
            WordItem(display: "wind", asset: "wind"),
            WordItem(display: "sand", asset: "sand"),
            WordItem(display: "rock", asset: "rock"),
            WordItem(display: "leaf", asset: "leaf"),
            WordItem(display: "plant", asset: "plant")
        ]),
        TypingLevel(id: 7, title: "Color World", words: [
            WordItem(display: "red", asset: "red"),
            WordItem(display: "blue", asset: "blue"),
            WordItem(display: "pink", asset: "pink"),
            WordItem(display: "gold", asset: "gold"),
            WordItem(display: "gray", asset: "gray"),
            WordItem(display: "green", asset: "green"),
            WordItem(display: "black", asset: "black"),
            WordItem(display: "white", asset: "white"),
            WordItem(display: "brown", asset: "brown"),
            WordItem(display: "purple", asset: "purple")
        ]),
        TypingLevel(id: 8, title: "Fruit Basket", words: [
            WordItem(display: "kiwi", asset: "kiwi"),
            WordItem(display: "lime", asset: "lime"),
            WordItem(display: "pear", asset: "pear"),
            WordItem(display: "plum", asset: "plum"),
            WordItem(display: "apple", asset: "apple"),
            WordItem(display: "lemon", asset: "lemon"),
            WordItem(display: "melon", asset: "melon"),
            WordItem(display: "grape", asset: "grape"),
            WordItem(display: "berry", asset: "berry"),
            WordItem(display: "peach", asset: "peach")
        ]),
        TypingLevel(id: 9, title: "Clothing Collection", words: [
            WordItem(display: "hat", asset: "hat"),
            WordItem(display: "sock", asset: "sock"),
            WordItem(display: "shoe", asset: "shoe"),
            WordItem(display: "coat", asset: "coat"),
            WordItem(display: "vest", asset: "vest"),
            WordItem(display: "shirt", asset: "shirt"),
            WordItem(display: "dress", asset: "dress"),
            WordItem(display: "pants", asset: "pants"),
            WordItem(display: "scarf", asset: "scarf"),
            WordItem(display: "glove", asset: "gloves")
        ]),
        TypingLevel(id: 10, title: "Home Sweet Home", words: [
            WordItem(display: "chair", asset: "chair"),
            WordItem(display: "table", asset: "table"),
            WordItem(display: "bed", asset: "bed"),
            WordItem(display: "clock", asset: "clock"),
            WordItem(display: "couch", asset: "couch"),
            WordItem(display: "stove", asset: "stove"),
            WordItem(display: "sink", asset: "sink"),
            WordItem(display: "lamp", asset: "lamp"),
            WordItem(display: "rug", asset: "rug"),
            WordItem(display: "desk", asset: "desk")
        ]),
        TypingLevel(id: 11, title: "Animal Kingdom I", words: [
            WordItem(display: "horse", asset: "horse"),
            WordItem(display: "sheep", asset: "sheep"),
            WordItem(display: "goose", asset: "goose"),
            WordItem(display: "mouse", asset: "mouse"),
            WordItem(display: "tiger", asset: "tiger"),
            WordItem(display: "zebra", asset: "zebra"),
            WordItem(display: "panda", asset: "panda"),
            WordItem(display: "koala", asset: "koala"),
            WordItem(display: "camel", asset: "camel"),
            WordItem(display: "shark", asset: "shark")
        ]),
        TypingLevel(id: 12, title: "Yummy Snacks", words: [
            WordItem(display: "pizza", asset: "pizza"),
            WordItem(display: "bread", asset: "bread"),
            WordItem(display: "candy", asset: "candy"),
            WordItem(display: "sushi", asset: "sushi"),
            WordItem(display: "toast", asset: "toast"),
            WordItem(display: "juice", asset: "juice"),
            WordItem(display: "water", asset: "water"),
            WordItem(display: "cookie", asset: "cookie"),
            WordItem(display: "donut", asset: "donut"),
            WordItem(display: "burger", asset: "burger")
        ]),
        TypingLevel(id: 13, title: "On The Move", words: [
            WordItem(display: "car", asset: "car"),
            WordItem(display: "boat", asset: "boat"),
            WordItem(display: "train", asset: "train"),
            WordItem(display: "plane", asset: "plane"),
            WordItem(display: "truck", asset: "truck"),
            WordItem(display: "taxi", asset: "taxi"),
            WordItem(display: "canoe", asset: "canoe"),
            WordItem(display: "ship", asset: "ship"),
            WordItem(display: "rocket", asset: "rocket"),
            WordItem(display: "subway", asset: "subway")
        ]),
        TypingLevel(id: 14, title: "School Supplies", words: [
            WordItem(display: "pen", asset: "pen"),
            WordItem(display: "glue", asset: "glue"),
            WordItem(display: "ruler", asset: "ruler"),
            WordItem(display: "paper", asset: "paper"),
            WordItem(display: "book", asset: "book"),
            WordItem(display: "chalk", asset: "chalk"),
            WordItem(display: "paint", asset: "paint"),
            WordItem(display: "pencil", asset: "pencil"),
            WordItem(display: "eraser", asset: "eraser"),
            WordItem(display: "crayon", asset: "crayon")
        ]),
        TypingLevel(id: 15, title: "Compound Connections", words: [
            WordItem(display: "sunflower", asset: "sunflower"),
            WordItem(display: "rainbow", asset: "rainbow"),
            WordItem(display: "cupcake", asset: "cupcake"),
            WordItem(display: "pancake", asset: "pancake"),
            WordItem(display: "starfish", asset: "starfish"),
            WordItem(display: "snowman", asset: "snowman"),
            WordItem(display: "cowboy", asset: "cowboy"),
            WordItem(display: "popcorn", asset: "popcorn"),
            WordItem(display: "lipstick", asset: "lipstick"),
            WordItem(display: "football", asset: "football")
        ]),
        TypingLevel(id: 16, title: "Jobs And People", words: [
            WordItem(display: "chef", asset: "chef"),
            WordItem(display: "king", asset: "king"),
            WordItem(display: "queen", asset: "queen"),
            WordItem(display: "pilot", asset: "pilot"),
            WordItem(display: "nurse", asset: "nurse"),
            WordItem(display: "judge", asset: "judge"),
            WordItem(display: "artist", asset: "artist"),
            WordItem(display: "farmer", asset: "farmer"),
            WordItem(display: "doctor", asset: "doctor"),
            WordItem(display: "police", asset: "police")
        ]),
        TypingLevel(id: 17, title: "Music Makers", words: [
            WordItem(display: "drum", asset: "drums"),
            WordItem(display: "harp", asset: "harp"),
            WordItem(display: "tuba", asset: "tuba"),
            WordItem(display: "piano", asset: "piano"),
            WordItem(display: "flute", asset: "flute"),
            WordItem(display: "banjo", asset: "banjo"),
            WordItem(display: "cello", asset: "cello"),
            WordItem(display: "violin", asset: "violin"),
            WordItem(display: "guitar", asset: "guitar"),
            WordItem(display: "trumpet", asset: "trumpet")
        ]),
        TypingLevel(id: 18, title: "Vegetable Patch", words: [
            WordItem(display: "corn", asset: "corn"),
            WordItem(display: "peas", asset: "peas"),
            WordItem(display: "bean", asset: "bean"),
            WordItem(display: "yam", asset: "yam"),
            WordItem(display: "onion", asset: "onion"),
            WordItem(display: "carrot", asset: "carrot"),
            WordItem(display: "potato", asset: "potato"),
            WordItem(display: "tomato", asset: "tomato"),
            WordItem(display: "radish", asset: "radish"),
            WordItem(display: "squash", asset: "squash")
        ]),
        TypingLevel(id: 19, title: "Animal Kingdom II", words: [
            WordItem(display: "giraffe", asset: "giraffe"),
            WordItem(display: "dolphin", asset: "dolphin"),
            WordItem(display: "penguin", asset: "penguin"),
            WordItem(display: "octopus", asset: "octopus"),
            WordItem(display: "gorilla", asset: "gorilla"),
            WordItem(display: "hamster", asset: "hamster"),
            WordItem(display: "leopard", asset: "leopard"),
            WordItem(display: "lobster", asset: "lobster"),
            WordItem(display: "ostrich", asset: "ostrich"),
            WordItem(display: "elephant", asset: "elephant")
        ]),
        TypingLevel(id: 20, title: "Master Speller", words: [
            WordItem(display: "butterfly", asset: "butterfly"),
            WordItem(display: "dinosaur", asset: "dinosaur"),
            WordItem(display: "astronaut", asset: "astronaut"),
            WordItem(display: "umbrella", asset: "umbrella"),
            WordItem(display: "telescope", asset: "telescope"),
            WordItem(display: "pineapple", asset: "pineapple"),
            WordItem(display: "crocodile", asset: "crocodile"),
            WordItem(display: "helicopter", asset: "helicopter"),
            WordItem(display: "strawberry", asset: "strawberry"),
            WordItem(display: "thermometer", asset: "thermometer")
        ])
    ],
    
    "lv-LV": [
        TypingLevel(id: 1, title: "Īsie vārdi", words: [
            WordItem(display: "māja", asset: "house"), WordItem(display: "suns", asset: "dog"), WordItem(display: "kaķis", asset: "cat"), WordItem(display: "koks", asset: "tree"), WordItem(display: "ūdens", asset: "water"), WordItem(display: "saule", asset: "sun"), WordItem(display: "piens", asset: "milk"), WordItem(display: "maize", asset: "bread"), WordItem(display: "sāls", asset: "salt"), WordItem(display: "mežs", asset: "forest")
        ]),
        TypingLevel(id: 2, title: "Ķermeņa daļas", words: [
            WordItem(display: "acs", asset: "eye"), WordItem(display: "auss", asset: "ear"), WordItem(display: "roka", asset: "hand"), WordItem(display: "kāja", asset: "leg"), WordItem(display: "deguns", asset: "nose"), WordItem(display: "mute", asset: "mouth"), WordItem(display: "mats", asset: "hair"), WordItem(display: "pēda", asset: "foot"), WordItem(display: "pirsts", asset: "finger"), WordItem(display: "galva", asset: "head")
        ]),
        TypingLevel(id: 3, title: "Daba", words: [
            WordItem(display: "upe", asset: "river"), WordItem(display: "jūra", asset: "sea"), WordItem(display: "kalns", asset: "mountain"), WordItem(display: "zāle", asset: "grass"), WordItem(display: "lapas", asset: "leaves"), WordItem(display: "zieds", asset: "flower"), WordItem(display: "vējš", asset: "wind"), WordItem(display: "lietus", asset: "rain"), WordItem(display: "sniegs", asset: "snow"), WordItem(display: "mākonis", asset: "cloud")
        ]),
        TypingLevel(id: 4, title: "Četri burti", words: [
            WordItem(display: "lācis", asset: "bear"), WordItem(display: "vads", asset: "wire"), WordItem(display: "logs", asset: "window"), WordItem(display: "galds", asset: "table"), WordItem(display: "soma", asset: "bag"), WordItem(display: "lapa", asset: "leaf"), WordItem(display: "siers", asset: "cheese"), WordItem(display: "olas", asset: "eggs"), WordItem(display: "medus", asset: "honey"), WordItem(display: "tilts", asset: "bridge")
        ]),
        TypingLevel(id: 5, title: "Garumzīmes", words: [
            WordItem(display: "māte", asset: "mother"), WordItem(display: "tētis", asset: "father"), WordItem(display: "brālis", asset: "brother"), WordItem(display: "māsa", asset: "sister"), WordItem(display: "kūka", asset: "cake"), WordItem(display: "vārds", asset: "name"), WordItem(display: "stāsts", asset: "story"), WordItem(display: "jā", asset: "yes"), WordItem(display: "nē", asset: "no"), WordItem(display: "rīt", asset: "tomorrow")
        ]),
        TypingLevel(id: 6, title: "Mīkstinājuma zīmes", words: [
            WordItem(display: "ceļš", asset: "road"), WordItem(display: "pļava", asset: "meadow"), WordItem(display: "gaļa", asset: "meat"), WordItem(display: "viņa", asset: "she"), WordItem(display: "viņš", asset: "he"), WordItem(display: "lācis", asset: "bear"), WordItem(display: "ķirsis", asset: "cherry"), WordItem(display: "ģimene", asset: "family"), WordItem(display: "ķepa", asset: "paw"), WordItem(display: "eļļa", asset: "oil")
        ]),
        TypingLevel(id: 7, title: "Krāsu pasaule", words: [
            WordItem(display: "sarkans", asset: "red"), WordItem(display: "zils", asset: "blue"), WordItem(display: "zaļš", asset: "green"), WordItem(display: "dzeltens", asset: "yellow"), WordItem(display: "balts", asset: "white"), WordItem(display: "melns", asset: "black"), WordItem(display: "pelēks", asset: "gray"), WordItem(display: "brūns", asset: "brown"), WordItem(display: "rozā", asset: "pink"), WordItem(display: "oranžs", asset: "orange")
        ]),
        TypingLevel(id: 8, title: "Augļu grozs", words: [
            WordItem(display: "ābols", asset: "apple"), WordItem(display: "bumbieris", asset: "pear"), WordItem(display: "citrons", asset: "lemon"), WordItem(display: "zemene", asset: "strawberry"), WordItem(display: "plūme", asset: "plum"), WordItem(display: "ķirsis", asset: "cherry"), WordItem(display: "vīnoga", asset: "grape"), WordItem(display: "banāns", asset: "banana"), WordItem(display: "melle", asset: "blueberry"), WordItem(display: "persiks", asset: "peach")
        ]),
        TypingLevel(id: 9, title: "Apģērbs", words: [
            WordItem(display: "cepure", asset: "hat"), WordItem(display: "zeķe", asset: "sock"), WordItem(display: "kurpe", asset: "shoe"), WordItem(display: "mētelis", asset: "coat"), WordItem(display: "krekls", asset: "shirt"), WordItem(display: "kleita", asset: "dress"), WordItem(display: "bikses", asset: "pants"), WordItem(display: "jaka", asset: "jacket"), WordItem(display: "šalle", asset: "scarf"), WordItem(display: "cimdi", asset: "gloves")
        ]),
        TypingLevel(id: 10, title: "Mājas lietas", words: [
            WordItem(display: "krēsls", asset: "chair"), WordItem(display: "galds", asset: "table"), WordItem(display: "gulta", asset: "bed"), WordItem(display: "skapis", asset: "closet"), WordItem(display: "logs", asset: "window"), WordItem(display: "durvis", asset: "door"), WordItem(display: "virtuve", asset: "kitchen"), WordItem(display: "panna", asset: "pan"), WordItem(display: "karote", asset: "spoon"), WordItem(display: "dakša", asset: "fork")
        ]),
        TypingLevel(id: 11, title: "Dzīvnieki I", words: [
            WordItem(display: "zirgs", asset: "horse"), WordItem(display: "govs", asset: "cow"), WordItem(display: "aita", asset: "sheep"), WordItem(display: "cūka", asset: "pig"), WordItem(display: "vista", asset: "chicken"), WordItem(display: "gailis", asset: "rooster"), WordItem(display: "pīle", asset: "duck"), WordItem(display: "zoss", asset: "goose"), WordItem(display: "kaķēns", asset: "kitten"), WordItem(display: "kucēns", asset: "puppy")
        ]),
        TypingLevel(id: 12, title: "Ēdieni", words: [
            WordItem(display: "zupa", asset: "soup"), WordItem(display: "putra", asset: "porridge"), WordItem(display: "desa", asset: "sausage"), WordItem(display: "maize", asset: "bread"), WordItem(display: "siers", asset: "cheese"), WordItem(display: "rīsi", asset: "rice"), WordItem(display: "milti", asset: "flour"), WordItem(display: "cukurs", asset: "sugar"), WordItem(display: "pipari", asset: "pepper"), WordItem(display: "sula", asset: "juice")
        ]),
        TypingLevel(id: 13, title: "Transports", words: [
            WordItem(display: "auto", asset: "car"), WordItem(display: "laiva", asset: "boat"), WordItem(display: "vilciens", asset: "train"), WordItem(display: "kuģis", asset: "ship"), WordItem(display: "lidmašīna", asset: "plane"), WordItem(display: "velosipēds", asset: "bicycle"), WordItem(display: "tramvajs", asset: "tram"), WordItem(display: "autobuss", asset: "bus"), WordItem(display: "taksometrs", asset: "taxi"), WordItem(display: "motocikls", asset: "motorcycle")
        ]),
        TypingLevel(id: 14, title: "Skolas piederumi", words: [
            WordItem(display: "pildspalva", asset: "pen"), WordItem(display: "zīmulis", asset: "pencil"), WordItem(display: "dzēšgumija", asset: "eraser"), WordItem(display: "papīrs", asset: "paper"), WordItem(display: "grāmata", asset: "book"), WordItem(display: "burtnīca", asset: "notebook"), WordItem(display: "lineāls", asset: "ruler"), WordItem(display: "līme", asset: "glue"), WordItem(display: "šķēres", asset: "scissors"), WordItem(display: "soma", asset: "bag")
        ]),
        TypingLevel(id: 15, title: "Salikteņi", words: [
            WordItem(display: "saulespuķe", asset: "sunflower"), WordItem(display: "varavīksne", asset: "rainbow"), WordItem(display: "sniegavīrs", asset: "snowman"), WordItem(display: "pulkstenis", asset: "clock"), WordItem(display: "zibens", asset: "lightning"), WordItem(display: "ziemeļbriedis", asset: "reindeer"), WordItem(display: "skaņdarbs", asset: "music_piece"), WordItem(display: "tējkanna", asset: "teapot"), WordItem(display: "mežmala", asset: "forest_edge"), WordItem(display: "mājsaimniece", asset: "housewife")
        ]),
        TypingLevel(id: 16, title: "Profesijas", words: [
            WordItem(display: "pavārs", asset: "chef"), WordItem(display: "ārsts", asset: "doctor"), WordItem(display: "skolotājs", asset: "teacher"), WordItem(display: "policists", asset: "police"), WordItem(display: "šoferis", asset: "driver"), WordItem(display: "mākslinieks", asset: "artist"), WordItem(display: "pārdevējs", asset: "seller"), WordItem(display: "zemnieks", asset: "farmer"), WordItem(display: "karavīrs", asset: "soldier"), WordItem(display: "pilots", asset: "pilot")
        ]),
        TypingLevel(id: 17, title: "Mūzika", words: [
            WordItem(display: "bungas", asset: "drums"), WordItem(display: "klavieres", asset: "piano"), WordItem(display: "vijole", asset: "violin"), WordItem(display: "ģitāra", asset: "guitar"), WordItem(display: "taure", asset: "trumpet"), WordItem(display: "stabule", asset: "flute"), WordItem(display: "dziesma", asset: "song"), WordItem(display: "koris", asset: "choir"), WordItem(display: "akordeons", asset: "accordion"), WordItem(display: "skaņa", asset: "sound")
        ]),
        TypingLevel(id: 18, title: "Dārzeņi", words: [
            WordItem(display: "kartupelis", asset: "potato"), WordItem(display: "burkāns", asset: "carrot"), WordItem(display: "kāposts", asset: "cabbage"), WordItem(display: "biete", asset: "beet"), WordItem(display: "sīpols", asset: "onion"), WordItem(display: "ķiploks", asset: "garlic"), WordItem(display: "gurķis", asset: "cucumber"), WordItem(display: "tomāts", asset: "tomato"), WordItem(display: "pupa", asset: "bean"), WordItem(display: "zirnis", asset: "pea")
        ]),
        TypingLevel(id: 19, title: "Savvaļa", words: [
            WordItem(display: "zilonis", asset: "elephant"), WordItem(display: "lauva", asset: "lion"), WordItem(display: "tīģeris", asset: "tiger"), WordItem(display: "pērtiķis", asset: "monkey"), WordItem(display: "žirafe", asset: "giraffe"), WordItem(display: "lapsa", asset: "fox"), WordItem(display: "vilks", asset: "wolf"), WordItem(display: "vabole", asset: "beetle"), WordItem(display: "taurenis", asset: "butterfly"), WordItem(display: "skudra", asset: "ant")
        ]),
        TypingLevel(id: 20, title: "Meistars", words: [
            WordItem(display: "pārsteigums", asset: "surprise"), WordItem(display: "iedvesma", asset: "inspiration"), WordItem(display: "brīvība", asset: "freedom"), WordItem(display: "draudzība", asset: "friendship"), WordItem(display: "piedzīvojums", asset: "adventure"), WordItem(display: "veiksme", asset: "luck"), WordItem(display: "zināšanas", asset: "knowledge"), WordItem(display: "sajūta", asset: "feeling"), WordItem(display: "mīlestība", asset: "love"), WordItem(display: "atbildība", asset: "responsibility")
        ])
    ]
]
