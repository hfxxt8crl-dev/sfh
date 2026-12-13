//
//  Server+TLS.swift
//  feather
//
//  Created by samara on 22.08.2024.
//  Copyright © 2024 Lakr Aream. All Rights Reserved.
//  ORIGINALLY LICENSED UNDER GPL-3.0, MODIFIED FOR USE FOR FEATHER
//

import Foundation
import NIOSSL
import NIOTLS
import Vapor
import SystemConfiguration.CaptiveNetwork

// MARK: - Class extension: TLS/Setup
extension ServerInstaller {
	// MARK: Setup
	private static let env: Environment = {
		var env = try! Environment.detect()
		try! LoggingSystem.bootstrap(from: &env)
		return env
	}()
	
	static func setupApp(port: Int) throws -> Application {
		let app = Application(env)
		app.threadPool = .init(numberOfThreads: 1)
		
		if ServerInstaller.getServerMethod() != 1 {
			if let tls = try Self.tls() {
				app.http.server.configuration.tlsConfiguration = tls
			}
		}
		
		app.http.server.configuration.hostname = Self.sni
		app.http.server.configuration.tcpNoDelay = true
		app.http.server.configuration.address = .hostname("0.0.0.0", port: port)
		app.http.server.configuration.port = port
		app.routes.defaultMaxBodySize = "128mb"
		app.routes.caseInsensitive = false
		
		return app
	}
	
	// MARK: Files/IP
	static let sni: String = {
		let localhost = "127.0.0.1"
		
		if getServerMethod() == 1 {
			return !ServerInstaller.getIPFix()
			? (getLocalAddress() ?? localhost)
			: localhost
		} else {
			// A wildcard name (*.example.com) cannot be opened in a browser: use one concrete subdomain.
			guard let name = readCommonName(), !name.isEmpty else {
				return localhost
			}
			return name.replacingOccurrences(of: "*", with: "nika\(Int.random(in: 10000...99999))")
		}
	}()
	
	static func tls() throws -> TLSConfiguration? {
		guard
			let crt = getUrl("server", ext: "crt"),
			let pem = getUrl("server", ext: "pem")
		else {
			return nil
		}
		
		do {
			return try TLSConfiguration.makeServerConfiguration(
				certificateChain: NIOSSLCertificate.fromPEMFile(crt.path).map {
					NIOSSLCertificateSource.certificate($0)
				},
				privateKey: .privateKey(
					try NIOSSLPrivateKey(file: pem.path, format: .pem)
				)
			)
		} catch {
			// A broken certificate must not crash the install screen: start without TLS instead.
			// The install screen tells the user that a valid certificate is required.
			print("Invalid server SSL certificate, starting without TLS: \(error)")
			return nil
		}
	}
	
	static func readCommonName() -> String? {
		guard let url = getUrl("commonName", ext: "txt") else {
			return nil
		}
		
		return try? String(contentsOf: url, encoding: .utf8)
			.trimmingCharacters(in: .whitespacesAndNewlines)
	}
}

extension ServerInstaller {
	static func getUrl(_ name: String, ext: String) -> URL? {
		let fileManager = FileManager.default
		
		let serverURL = URL.documentsDirectory.appendingPathComponent("App").appendingPathComponent("Server").appendingPathComponent("\(name).\(ext)")
		if fileManager.fileExists(atPath: serverURL.path) {
			return serverURL
		}
		
		let documentsURL = URL.documentsDirectory.appendingPathComponent("\(name).\(ext)")
		if fileManager.fileExists(atPath: documentsURL.path) {
			return documentsURL
		}
		
		let oldServerURL = URL.documentsDirectory.appendingPathComponent("Server").appendingPathComponent("\(name).\(ext)")
		if fileManager.fileExists(atPath: oldServerURL.path) {
			return oldServerURL
		}
		
		return Bundle.main.url(forResource: name, withExtension: ext)
	}
	
	static func getLocalAddress() -> String? {
		var address: String?
		var ifaddr: UnsafeMutablePointer<ifaddrs>?
		
		if getifaddrs(&ifaddr) == 0 {
			var ptr = ifaddr
			while ptr != nil {
				let interface = ptr!.pointee
				let addrFamily = interface.ifa_addr.pointee.sa_family
				
				if addrFamily == UInt8(AF_INET) {
					
					let name = String(cString: interface.ifa_name)
					if name == "en0" || name == "pdp_ip0" {
						
						var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
						if getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
									   &hostname, socklen_t(hostname.count),
									   nil, socklen_t(0), NI_NUMERICHOST) == 0 {
							address = String(cString: hostname)
						}
						
					}
				}
				ptr = ptr!.pointee.ifa_next
			}
			freeifaddrs(ifaddr)
		}
		
		return address
	}
}

extension ServerInstaller {
    /// True only when the certificate and key used by the built-in server are real PEM files.
    static func hasValidCertificates() -> Bool {
        guard
            let crtUrl = getUrl("server", ext: "crt"),
            let pemUrl = getUrl("server", ext: "pem"),
            let crt = try? String(contentsOf: crtUrl, encoding: .utf8),
            let pem = try? String(contentsOf: pemUrl, encoding: .utf8)
        else {
            return false
        }
        return crt.contains("-----BEGIN CERTIFICATE-----") && pem.contains("PRIVATE KEY-----")
    }
}

extension ServerInstaller {
    /// Explains why the built-in installer cannot run: its SSL pack is missing or invalid.
    static var missingCertificateError: NSError {
        NSError(domain: "NIKASIGN.Install", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "The built-in installer needs a valid SSL pack, which is not available. Use Share to install the signed app with SideStore or AltStore."
        ])
    }

    /// Explains why the install link cannot work: the local server does not answer over HTTPS.
    static var unreachableError: NSError {
        NSError(domain: "NIKASIGN.Install", code: 2, userInfo: [
            NSLocalizedDescriptionKey: "The local install server cannot be reached over HTTPS. Use Share to install the signed app with SideStore or AltStore."
        ])
    }

    /// True only when the install server answers over HTTPS, so the install link can succeed.
    static func isReachable(_ url: URL) async -> Bool {
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        do {
            _ = try await URLSession.shared.data(for: request)
            return true
        } catch {
            print("Install server is not reachable: \(error)")
            return false
        }
    }
}
