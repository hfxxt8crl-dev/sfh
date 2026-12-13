//
//  InstallFailure.swift
//  NIKASIGN
//

import Foundation

/// Install errors with messages the user can act on.
enum InstallFailure: LocalizedError {
	case pairingMissing
	case deviceConnection
	case other(String)

	var errorDescription: String? {
		switch self {
		case .pairingMissing:
			return "The pairing file is missing. Import the pairing file of this iPad, then try again."
		case .deviceConnection:
			return "Could not connect to this iPad. Make sure LocalDevVPN is on, and that the pairing file belongs to this iPad."
		case .other(let message):
			return message
		}
	}

	/// Turns any error from the install pipeline into a failure the user can act on.
	static func from(_ error: Error) -> InstallFailure {
		if let failure = error as? InstallFailure {
			return failure
		}
		if "\(type(of: error))".contains("IDeviceSwiftError") {
			return .deviceConnection
		}
		return .other(error.localizedDescription)
	}
}
