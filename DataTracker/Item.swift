//
//  Item.swift
//  DataTracker
//
//  Created by Gerard Grundy on 24/5/2026.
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
