//
//  AppError.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
// AppError.swift
// All app errors in one file, so Views show one clear message.

import Foundation

enum FirebaseError: LocalizedError {
    case notConfigured
    case badResponse
    case api(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Firebase configuration is missing. Check the database URL and GoogleService-Info.plist."
        case .badResponse:
            return "Firebase returned an unreadable answer."
        case .api(let m):
            return m
        }
    }
}

enum ChatError: LocalizedError {
    case api(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .api(let m): return m
        case .badResponse: return "Could not read the server response."
        }
    }
}
