//
//  LogsModel.swift
//  NIKA SIGN
//
//  Created by Nagata Asami on 8/10/25.
//


struct LogEntry: Identifiable, Equatable {
    let id = UUID()
    let message: String
}
