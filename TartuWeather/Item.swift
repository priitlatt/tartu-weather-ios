//
//  Item.swift
//  TartuWeather
//
//  Created by Priit Lätt on 18.12.2026.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
