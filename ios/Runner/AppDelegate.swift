import CryptoKit
import Flutter
import Foundation
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KarloPayIosBridge") {
      KarloPayIosBridge.shared.register(with: registrar.messenger())
    }
  }
}

// MARK: - KarloPay iOS Native SDK Engine (1:1 parity with com.karlopay:karlopay-android:0.12.0)

private struct KarloPayIosError: Error {
  let code: String
  let message: String
  let httpCode: Int?
  let requestId: String?

  init(_ code: String, _ message: String, httpCode: Int? = nil, requestId: String? = nil) {
    self.code = code
    self.message = message
    self.httpCode = httpCode
    self.requestId = requestId
  }
}

private struct CachedEncryptionKey {
  let kid: String
  let publicKeyPem: String
  let fetchedAt: Date
}

final class KarloPayIosBridge {
  static let shared = KarloPayIosBridge()

  private let channelName = "mx.org.centrolibanes.arzsuite/karlopay_sdk"
  private var isInitialized = false
  private var baseUrl = "https://backend-production.karlopay.com/"
  private var encryptChd = true

  // In-memory state (matching KarloPaySdk.kt PCI rules: never persisted to disk, cleared after charge)
  private var accessToken: String?
  private var lastOrderId: Int64?
  private var lastOrderAmount: Double?
  private var lastCardInfo: [String: Any]?
  private var lastCardNumber: String?
  private var lastCardHolder: String?
  private var lastSecurityCode: String?
  private var lastCardToken: String?
  private var lastOtpSessionToken: String?
  private var lastOtpPurpose: String?
  private var cachedKey: CachedEncryptionKey?

  private lazy var urlSession: URLSession = {
    let cfg = URLSessionConfiguration.ephemeral
    cfg.timeoutIntervalForRequest = 30
    cfg.timeoutIntervalForResource = 45
    return URLSession(configuration: cfg)
  }()

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any] ?? [:]
      Task {
        do {
          let value = try await self.dispatch(method: call.method, args: args)
          DispatchQueue.main.async {
            result(value)
          }
        } catch let err as KarloPayIosError {
          var details: [String: Any] = [:]
          if let http = err.httpCode { details["httpCode"] = http }
          if let reqId = err.requestId { details["requestId"] = reqId }
          DispatchQueue.main.async {
            result(FlutterError(code: err.code, message: err.message, details: details))
          }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "UnknownError", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }

  private func requireInitialized() throws {
    if !isInitialized {
      throw KarloPayIosError("ConfigurationError", "KarloPay SDK no inicializado: llama a initialize(...) antes de usarlo.")
    }
  }

  private func clearCardData() {
    lastSecurityCode = nil
    lastCardNumber = nil
    lastCardToken = nil
    lastCardHolder = nil
    lastCardInfo = nil
  }

  private func dispatch(method: String, args: [String: Any]) async throws -> Any? {
    switch method {
    case "initialize":
      let env = (args["environment"] as? String)?.lowercased() ?? "production"
      baseUrl = (env == "sandbox")
        ? "https://backend-staging.karlopay.com/"
        : "https://backend-production.karlopay.com/"
      isInitialized = true
      return ["initialized": true, "environment": env]

    case "login":
      try requireInitialized()
      let email = args["email"] as? String ?? ""
      let password = args["password"] as? String ?? ""
      let json = try await requestJson(
        path: "api/auth/login",
        method: "POST",
        body: ["email": email, "password": password],
        authenticated: false
      )
      guard let session = json["session"] as? [String: Any],
            let token = session["access_token"] as? String else {
        throw KarloPayIosError("AuthenticationError", "Credenciales inválidas al iniciar sesión en KarloPay.")
      }
      let expiresIn = session["expiresIn"] as? String ?? ""
      accessToken = token
      return ["accessToken": token, "expiresAt": expiresIn]

    case "createOrder":
      try requireInitialized()
      let total = (args["total"] as? NSNumber)?.doubleValue ?? 0.0
      let numberOfOrder = (args["numberOfOrder"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
      let foreignId = args["foreignId"] as? String ?? "0"
      let fullName = args["fullName"] as? String ?? "Socio"
      let email = args["email"] as? String ?? "sistemas@centrolibanes.org.mx"
      let phones = (args["phoneNumbers"] as? [Any])?.compactMap { "\($0)" } ?? ["5500000000"]
      let desc = args["description"] as? String ?? "Inscripción Centro Libanés"

      let isoNow = ISO8601DateFormatter().string(from: Date())
      var payload: [String: Any] = [
        "businessArea": "ventas",
        "status": "R",
        "createdDate": isoNow,
        "total": total,
        "tips": 0.0,
        "customer": [
          "foreignId": foreignId,
          "fullName": fullName,
          "email": email,
          "phoneNumbers": phones.isEmpty ? ["5500000000"] : phones,
        ],
        "operations": [
          ["description": desc, "quantity": 1.0, "price": total],
        ],
      ]
      if let num = numberOfOrder, !num.isEmpty {
        payload["numberOfOrder"] = num
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/orders/create-or-update-from-sdk",
        method: "POST",
        body: payload
      )
      guard let orderId = (json["OrderId"] as? NSNumber)?.int64Value else {
        throw KarloPayIosError("ApiError", "No se recibió OrderId de KarloPay.")
      }
      lastOrderId = orderId
      lastOrderAmount = total
      return ["orderId": orderId, "paymentOptions": []]

    case "getOrderDetail":
      try requireInitialized()
      var queryItems: [URLQueryItem] = []
      if let oid = (args["orderId"] as? NSNumber)?.int64Value {
        queryItems.append(URLQueryItem(name: "orderId", value: "\(oid)"))
      }
      if let num = args["numberOfOrder"] as? String, !num.isEmpty {
        queryItems.append(URLQueryItem(name: "numberOfOrder", value: num))
      }
      if queryItems.isEmpty {
        throw KarloPayIosError("ValidationError", "Indica orderId o numberOfOrder en getOrderDetail.")
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/orders/detail",
        method: "GET",
        query: queryItems
      )
      guard let out = json["outPut"] as? [String: Any],
            let oid = (out["orderId"] as? NSNumber)?.int64Value else {
        throw KarloPayIosError("ApiError", "Orden no encontrada en KarloPay.")
      }
      let total = (out["total"] as? NSNumber)?.doubleValue ?? 0.0
      lastOrderId = oid
      lastOrderAmount = total
      return [
        "orderId": oid,
        "numberOfOrder": out["numberOfOrder"] as? String ?? "",
        "status": out["status"] as? String ?? "",
        "total": total,
        "canPay": out["canPay"] as? Bool ?? false,
        "customerId": (out["customerId"] as? NSNumber)?.int64Value as Any,
      ]

    case "hasSavedCards":
      try requireInitialized()
      var queryItems: [URLQueryItem] = []
      if let cid = (args["customerId"] as? NSNumber)?.int64Value {
        queryItems.append(URLQueryItem(name: "customerId", value: "\(cid)"))
      }
      if let phone = args["phoneNumber"] as? String, !phone.isEmpty {
        queryItems.append(URLQueryItem(name: "phoneNumber", value: phone))
      }
      if queryItems.isEmpty {
        throw KarloPayIosError("ValidationError", "Indica customerId o phoneNumber.")
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/saved-cards/has",
        method: "GET",
        query: queryItems
      )
      let out = json["outPut"] as? [String: Any]
      return out?["hasSavedCards"] as? Bool ?? false

    case "sendWalletOtp":
      try requireInitialized()
      let purpose = ((args["purpose"] as? String)?.lowercased() == "save_card") ? "save_card" : "verify"
      var payload: [String: Any] = ["purpose": purpose]
      if let cid = (args["customerId"] as? NSNumber)?.int64Value { payload["customerId"] = cid }
      if let phone = args["phoneNumber"] as? String, !phone.isEmpty { payload["phoneNumber"] = phone }
      if let lada = args["lada"] as? String, !lada.isEmpty { payload["lada"] = lada }
      if let oid = (args["orderId"] as? NSNumber)?.int64Value ?? lastOrderId { payload["orderId"] = oid }
      if payload["customerId"] == nil && payload["phoneNumber"] == nil {
        throw KarloPayIosError("ValidationError", "Indica customerId o phoneNumber para enviar OTP.")
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/saved-cards/otp/send",
        method: "POST",
        body: payload
      )
      let out = json["outPut"] as? [String: Any] ?? [:]
      return [
        "expiresAt": out["expiresAt"] as? String ?? "",
        "expiresIn": (out["expiresIn"] as? NSNumber)?.intValue ?? 5,
        "purpose": out["purpose"] as? String ?? purpose,
      ]

    case "validateWalletOtp":
      try requireInitialized()
      let code = args["code"] as? String ?? ""
      let purpose = ((args["purpose"] as? String)?.lowercased() == "save_card") ? "save_card" : "verify"
      var payload: [String: Any] = ["code": code, "purpose": purpose]
      if let cid = (args["customerId"] as? NSNumber)?.int64Value { payload["customerId"] = cid }
      if let phone = args["phoneNumber"] as? String, !phone.isEmpty { payload["phoneNumber"] = phone }
      if let oid = (args["orderId"] as? NSNumber)?.int64Value ?? lastOrderId { payload["orderId"] = oid }
      let json = try await requestJson(
        path: "api/web-service-sdk/saved-cards/otp/validate",
        method: "POST",
        body: payload
      )
      guard let out = json["outPut"] as? [String: Any],
            let token = out["token"] as? String else {
        throw KarloPayIosError("ApiError", "Código OTP inválido o expirado.")
      }
      lastOtpSessionToken = token
      lastOtpPurpose = purpose
      return [
        "phoneWalletId": (out["phoneWalletId"] as? NSNumber)?.int64Value ?? 0,
        "expiresAt": out["expiresAt"] as? String ?? "",
        "expiresIn": (out["expiresIn"] as? NSNumber)?.intValue ?? 15,
      ]

    case "listSavedCards":
      try requireInitialized()
      guard let otpToken = lastOtpSessionToken else {
        throw KarloPayIosError("ConfigurationError", "No hay sesión OTP activa: valida el código de WhatsApp primero.")
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/saved-cards",
        method: "GET",
        query: [URLQueryItem(name: "otpSessionToken", value: otpToken)]
      )
      let list = json["outPut"] as? [[String: Any]] ?? []
      return list.map { Self.mapSavedCard($0) }

    case "saveCard":
      try requireInitialized()
      guard let otpToken = lastOtpSessionToken, lastOtpPurpose == "save_card" else {
        throw KarloPayIosError("ConfigurationError", "El OTP debe tener propósito save_card para guardar una tarjeta.")
      }
      let number = args["number"] as? String ?? ""
      let cvv = args["securityCode"] as? String ?? ""
      let mm = args["expiryMonth"] as? String ?? ""
      let yy = args["expiryYear"] as? String ?? ""
      let holder = args["cardHolder"] as? String ?? ""

      let cardInfo = try await fetchCardInfo(pan: number)
      let aggregator = cardInfo["paymentAggregator"] as? String ?? "fiserv"
      let formatPayment = cardInfo["formatPayment"] as? String ?? "credit"
      let bankFees = cardInfo["bankFees"] as? String ?? "prosa"

      var cardPayload: [String: Any] = ["cardHolder": holder]
      if let env = await tryEncryptFullCard(number: number, cvv: cvv, month: mm, year: yy) {
        cardPayload["encryptedCardData"] = env
      } else {
        cardPayload["number"] = number
        cardPayload["securityCode"] = cvv
        cardPayload["expiryMonth"] = mm
        cardPayload["expiryYear"] = yy
      }

      let body: [String: Any] = [
        "otpSessionToken": otpToken,
        "aggregator": aggregator,
        "methodPayment": formatPayment,
        "bankFees": bankFees,
        "card": cardPayload,
      ]
      let json = try await requestJson(
        path: "api/web-service-sdk/saved-cards",
        method: "POST",
        body: body
      )
      let out = json["outPut"] as? [String: Any] ?? [:]
      return Self.mapSavedCard(out)

    case "deleteSavedCard":
      try requireInitialized()
      guard let otpToken = lastOtpSessionToken else {
        throw KarloPayIosError("ConfigurationError", "No hay sesión OTP activa.")
      }
      let savedCardId = (args["savedCardId"] as? NSNumber)?.int64Value ?? 0
      var body: [String: Any] = ["otpSessionToken": otpToken]
      if let oid = (args["orderId"] as? NSNumber)?.int64Value ?? lastOrderId {
        body["orderId"] = oid
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/saved-cards/\(savedCardId)",
        method: "DELETE",
        body: body
      )
      let out = json["outPut"] as? [String: Any] ?? [:]
      return [
        "deleted": out["deleted"] as? Bool ?? true,
        "savedCardId": (out["savedCardId"] as? NSNumber)?.int64Value ?? savedCardId,
      ]

    case "precalculate":
      try requireInitialized()
      guard let oid = lastOrderId, let amt = lastOrderAmount else {
        throw KarloPayIosError("ConfigurationError", "No hay orden en contexto para precalcular.")
      }
      let pan = args["cardNumber"] as? String ?? ""
      let info = try await fetchCardInfo(pan: pan)
      lastCardInfo = info
      lastCardNumber = pan
      let json = try await requestJson(
        path: "api/web-service-sdk/payments/precalculate",
        method: "POST",
        body: [
          "orderId": oid,
          "methodPayment": info["methodPayment"] as? String ?? "visa",
          "formatPayment": info["formatPayment"] as? String ?? "credit",
          "bankFees": info["bankFees"] as? String ?? "prosa",
          "amount": (amt * 100).rounded() / 100,
        ]
      )
      let list = json["outPut"] as? [[String: Any]] ?? []
      return list.map { Self.mapPlan($0) }

    case "tokenize":
      try requireInitialized()
      guard let oid = lastOrderId, let info = lastCardInfo, let pan = lastCardNumber else {
        throw KarloPayIosError("ConfigurationError", "Ejecuta precalculate antes de tokenizar.")
      }
      let holder = args["cardHolder"] as? String ?? ""
      let cvv = args["securityCode"] as? String ?? ""
      let mm = args["expiryMonth"] as? String ?? ""
      let yy = args["expiryYear"] as? String ?? ""

      var cardObj: [String: Any] = [:]
      if let env = await tryEncryptFullCard(number: pan, cvv: cvv, month: mm, year: yy) {
        cardObj["encryptedCardData"] = env
      } else {
        cardObj["number"] = pan
        cardObj["securityCode"] = cvv
        cardObj["expiryDate"] = ["month": mm, "year": yy]
      }
      let json = try await requestJson(
        path: "api/online-payments/card-tokenization",
        method: "POST",
        body: [
          "orderId": oid,
          "methodPayment": info["formatPayment"] as? String ?? "credit",
          "card": cardObj,
        ]
      )
      guard let tok = json["outPut"] as? String, !tok.isEmpty else {
        throw KarloPayIosError("ApiError", "No se pudo tokenizar la tarjeta.")
      }
      lastCardHolder = holder
      lastSecurityCode = cvv
      lastCardToken = tok
      return ["token": tok]

    case "charge":
      defer { clearCardData() }
      try requireInitialized()
      guard let oid = lastOrderId,
            let info = lastCardInfo,
            let cardTok = lastCardToken,
            let cvv = lastSecurityCode,
            let holder = lastCardHolder else {
        throw KarloPayIosError("ConfigurationError", "Faltan datos de tokenización previa para cobrar.")
      }
      let tokenPayment = args["tokenPayment"] as? String ?? ""
      var body: [String: Any] = [
        "orderId": oid,
        "tokenPayment": tokenPayment,
        "methodPayment": info["formatPayment"] as? String ?? "credit",
        "cardToken": cardTok,
        "cardHolder": holder,
      ]
      if let env = await tryEncryptCvvOnly(cvv: cvv) {
        body["encryptedCardData"] = env
      } else {
        body["securityCode"] = cvv
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/payments/charge",
        method: "POST",
        body: body
      )
      let out = json["outPut"] as? [String: Any] ?? [:]
      return Self.mapOutcome(out)

    case "precalculateForSavedCard":
      try requireInitialized()
      guard let oid = lastOrderId, let amt = lastOrderAmount else {
        throw KarloPayIosError("ConfigurationError", "No hay orden activa en contexto.")
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/payments/precalculate",
        method: "POST",
        body: [
          "orderId": oid,
          "methodPayment": args["methodPayment"] as? String ?? "visa",
          "formatPayment": args["formatPayment"] as? String ?? "credit",
          "bankFees": args["bankFees"] as? String ?? "prosa",
          "amount": (amt * 100).rounded() / 100,
        ]
      )
      let list = json["outPut"] as? [[String: Any]] ?? []
      return list.map { Self.mapPlan($0) }

    case "chargeWithSavedCard":
      try requireInitialized()
      guard let oid = lastOrderId else {
        throw KarloPayIosError("ConfigurationError", "No hay orden activa en contexto.")
      }
      guard let otpToken = lastOtpSessionToken else {
        throw KarloPayIosError("ConfigurationError", "No hay sesión OTP activa para cobrar con tarjeta guardada.")
      }
      let savedCardId = (args["savedCardId"] as? NSNumber)?.int64Value ?? 0
      let tokenPayment = args["tokenPayment"] as? String ?? ""
      let holder = args["cardHolder"] as? String ?? "Titular"
      let cvv = (args["securityCode"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

      var body: [String: Any] = [
        "orderId": oid,
        "savedCardId": savedCardId,
        "tokenPayment": tokenPayment,
        "saveCardToken": otpToken,
        "cardHolder": holder,
      ]
      if let c = cvv, !c.isEmpty {
        if let env = await tryEncryptCvvOnly(cvv: c) {
          body["encryptedCardData"] = env
        } else {
          body["securityCode"] = c
        }
      }
      let json = try await requestJson(
        path: "api/web-service-sdk/payments/charge-with-saved-card",
        method: "POST",
        body: body
      )
      let out = json["outPut"] as? [String: Any] ?? [:]
      return Self.mapOutcome(out)

    case "getPaymentStatus":
      try requireInitialized()
      let pid = (args["paymentId"] as? NSNumber)?.int64Value ?? 0
      let json = try await requestJson(path: "api/web-service-sdk/payments/\(pid)/status", method: "GET")
      let out = json["outPut"] as? [String: Any] ?? [:]
      return Self.mapPaymentStatus(out)

    case "continueAfter3DSMethodForm":
      try requireInitialized()
      let pid = (args["paymentId"] as? NSNumber)?.int64Value ?? 0
      let json = try await requestJson(path: "api/web-service-sdk/payments/\(pid)/continue-3ds", method: "POST")
      let out = json["outPut"] as? [String: Any] ?? [:]
      return Self.mapPaymentStatus(out)

    case "awaitPaymentAfter3DS":
      try requireInitialized()
      let pid = (args["paymentId"] as? NSNumber)?.int64Value ?? 0
      let delays: [UInt64] = [2, 5, 10, 13]
      for d in delays {
        try await Task.sleep(nanoseconds: d * 1_000_000_000)
        let json = try await requestJson(path: "api/web-service-sdk/payments/\(pid)/status", method: "GET")
        let out = json["outPut"] as? [String: Any] ?? [:]
        let st = (out["status"] as? String ?? "").lowercased()
        let tds = out["threeDSecure"] as? [String: Any]
        let tdsProc = (tds?["statusProcessPayment"] as? String ?? "").uppercased()
        if st == "success" || tdsProc == "APPROVED" {
          return Self.mapPaymentResult(out)
        }
        if st == "failed" || tdsProc == "FAILED" {
          let errMsg = out["messageError"] as? String ?? "Autenticación 3DS rechazada"
          throw KarloPayIosError("ApiError", errMsg, httpCode: 402)
        }
      }
      throw KarloPayIosError("ApiError", "No se confirmó el pago 3DS a tiempo", httpCode: 408)

    default:
      throw KarloPayIosError("UnknownError", "Método no implementado: \(method)")
    }
  }

  private func fetchCardInfo(pan: String) async throws -> [String: Any] {
    let clean = pan.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? pan
    let json = try await requestJson(
      path: "api/online-payments/card-information/\(clean)/aggregator/fiserv",
      method: "GET"
    )
    guard let out = json["outPut"] as? [String: Any] else {
      throw KarloPayIosError("ApiError", "No se pudo obtener información BIN de la tarjeta.")
    }
    return out
  }

  // MARK: - Hybrid CHD Encryption (AES-256-GCM + RSA-OAEP-SHA256, matching JavaxCardEncryptor.kt)

  private func getEncryptionKey() async -> CachedEncryptionKey? {
    if let ck = cachedKey, Date().timeIntervalSince(ck.fetchedAt) < 270 {
      return ck
    }
    guard let json = try? await requestJson(path: "api/web-service-sdk/card-encryption-key", method: "GET"),
          let kid = json["kid"] as? String,
          let pem = json["publicKey"] as? String else {
      return nil
    }
    let fresh = CachedEncryptionKey(kid: kid, publicKeyPem: pem, fetchedAt: Date())
    cachedKey = fresh
    return fresh
  }

  private func tryEncryptFullCard(number: String, cvv: String, month: String, year: String) async -> [String: Any]? {
    guard encryptChd else { return nil }
    let payload: [String: Any] = [
      "number": number,
      "securityCode": cvv,
      "expiryDate": ["month": month, "year": year],
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: payload, options: []) else { return nil }
    return await sealEnvelope(plaintext: data)
  }

  private func tryEncryptCvvOnly(cvv: String) async -> [String: Any]? {
    guard encryptChd else { return nil }
    let payload: [String: Any] = ["securityCode": cvv]
    guard let data = try? JSONSerialization.data(withJSONObject: payload, options: []) else { return nil }
    return await sealEnvelope(plaintext: data)
  }

  private func sealEnvelope(plaintext: Data) async -> [String: Any]? {
    guard let keyInfo = await getEncryptionKey() else { return nil }
    let stripped = keyInfo.publicKeyPem
      .replacingOccurrences(of: "-----BEGIN PUBLIC KEY-----", with: "")
      .replacingOccurrences(of: "-----END PUBLIC KEY-----", with: "")
      .components(separatedBy: .whitespacesAndNewlines)
      .joined()
    guard let derData = Data(base64Encoded: stripped) else { return nil }

    let attrs: [CFString: Any] = [
      kSecAttrKeyType: kSecAttrKeyTypeRSA,
      kSecAttrKeyClass: kSecAttrKeyClassPublic,
    ]
    var secErr: Unmanaged<CFError>?
    guard let secKey = SecKeyCreateWithData(derData as CFData, attrs as CFDictionary, &secErr),
          SecKeyIsAlgorithmSupported(secKey, .encrypt, .rsaEncryptionOAEPSHA256) else {
      return nil
    }

    let symKey = SymmetricKey(size: .bits256)
    let aesKeyData = symKey.withUnsafeBytes { Data($0) }
    var ivBytes = [UInt8](repeating: 0, count: 12)
    guard SecRandomCopyBytes(kSecRandomDefault, ivBytes.count, &ivBytes) == errSecSuccess,
          let nonce = try? AES.GCM.Nonce(data: Data(ivBytes)),
          let sealed = try? AES.GCM.seal(plaintext, using: symKey, nonce: nonce) else {
      return nil
    }

    guard let encKeyCf = SecKeyCreateEncryptedData(secKey, .rsaEncryptionOAEPSHA256, aesKeyData as CFData, &secErr) else {
      return nil
    }
    let encKeyData = encKeyCf as Data
    let tsMillis = Int64(Date().timeIntervalSince1970 * 1000.0)

    return [
      "kid": keyInfo.kid,
      "alg": "RSA-OAEP-256",
      "enc": "A256GCM",
      "encryptedKey": encKeyData.base64EncodedString(),
      "iv": Data(ivBytes).base64EncodedString(),
      "ciphertext": sealed.ciphertext.base64EncodedString(),
      "tag": sealed.tag.base64EncodedString(),
      "ts": tsMillis,
    ]
  }

  // MARK: - HTTP Transport

  private func requestJson(
    path: String,
    method: String,
    query: [URLQueryItem]? = nil,
    body: [String: Any]? = nil,
    authenticated: Bool = true
  ) async throws -> [String: Any] {
    guard var comps = URLComponents(string: baseUrl + path) else {
      throw KarloPayIosError("ConfigurationError", "URL inválida en KarloPay iOS SDK.")
    }
    if let q = query, !q.isEmpty {
      comps.queryItems = q
    }
    guard let url = comps.url else {
      throw KarloPayIosError("ConfigurationError", "No se pudo construir URL de KarloPay.")
    }

    var req = URLRequest(url: url)
    req.httpMethod = method
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.setValue("application/json", forHTTPHeaderField: "Accept")
    req.setValue("karlopay-sdk/0.12.0 (ios)", forHTTPHeaderField: "X-KarloPay-SDK-Client")
    if authenticated, let tok = accessToken {
      req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
    }
    if let b = body {
      req.httpBody = try JSONSerialization.data(withJSONObject: b, options: [])
    }

    let (data, resp): (Data, URLResponse)
    do {
      (data, resp) = try await urlSession.data(for: req)
    } catch {
      throw KarloPayIosError("NetworkError", "Error de red conectando con KarloPay: \(error.localizedDescription)")
    }

    let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
    let parsed = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any] ?? [:]

    if status == 401 || status == 403 {
      let msg = (parsed["description"] as? String) ?? (parsed["message"] as? String) ?? "Sesión KarloPay expirada o no autorizada."
      throw KarloPayIosError("AuthenticationError", msg, httpCode: status)
    }
    if status < 200 || status >= 300 {
      let msg = (parsed["description"] as? String) ?? (parsed["message"] as? String) ?? "Error HTTP \(status) en KarloPay."
      throw KarloPayIosError("ApiError", msg, httpCode: status)
    }
    return parsed
  }

  // MARK: - Domain Mappers

  private static func mapSavedCard(_ d: [String: Any]) -> [String: Any] {
    let mp = d["methodPayment"] as? String ?? "visa"
    let fp = d["formatPayment"] as? String ?? mp
    return [
      "id": (d["id"] as? NSNumber)?.int64Value ?? 0,
      "lastFour": d["lastFour"] as? String ?? "0000",
      "paymentAggregator": d["paymentAggregator"] as? String ?? "fiserv",
      "methodPayment": mp,
      "formatPayment": fp,
      "bankFees": d["bankFees"] as? String ?? "prosa",
    ]
  }

  private static func mapPlan(_ d: [String: Any]) -> [String: Any] {
    return [
      "tokenPayment": d["tokenPayment"] as? String ?? "",
      "label": (d["labelPayment"] as? String) ?? (d["label"] as? String) ?? "Pago de contado",
      "methodPayment": d["methodPayment"] as? String ?? "visa",
      "formatPayment": d["formatPayment"] as? String ?? "credit",
      "months": (d["months"] as? NSNumber)?.intValue ?? 0,
      "originalAmount": (d["originalAmount"] as? NSNumber)?.doubleValue ?? 0.0,
      "totalCommissionToCustomer": (d["totalCommissionToCustomer"] as? NSNumber)?.doubleValue ?? 0.0,
      "totalPayment": (d["totalPayment"] as? NSNumber)?.doubleValue ?? 0.0,
      "paymentAggregator": d["paymentAggregator"] as? String ?? "fiserv",
    ]
  }

  private static func mapPaymentResult(_ d: [String: Any]) -> [String: Any?] {
    return [
      "paymentId": (d["paymentId"] as? NSNumber)?.int64Value ?? 0,
      "orderId": (d["orderId"] as? NSNumber)?.int64Value ?? 0,
      "status": d["status"] as? String ?? "",
      "authorizationCode": d["authorizationCode"] as? String,
      "total": (d["total"] as? NSNumber)?.doubleValue,
      "savedCardId": (d["savedCardId"] as? NSNumber)?.int64Value,
      "paymentAggregator": d["paymentAggregator"] as? String,
      "messageError": d["messageError"] as? String,
    ]
  }

  private static func mapThreeDS(_ tds: [String: Any]?) -> [String: Any?]? {
    guard let tds = tds else { return nil }
    var paramsMap: [String: Any?]?
    if let p = tds["params"] as? [String: Any],
       let acs = p["acsURL"] as? String, !acs.isEmpty,
       let creq = p["cReq"] as? String, !creq.isEmpty {
      paramsMap = [
        "acsURL": acs,
        "cReq": creq,
        "threeDSSessionData": p["threeDSSessionData"] as? String,
        "termURL": p["termURL"] as? String,
      ]
    }
    return [
      "methodForm": tds["methodForm"] as? String,
      "secure3dTransId": tds["secure3dTransId"] as? String,
      "statusProcessPayment": tds["statusProcessPayment"] as? String,
      "params": paramsMap,
    ]
  }

  private static func mapPaymentStatus(_ d: [String: Any]) -> [String: Any?] {
    var base = mapPaymentResult(d)
    base["threeDSecure"] = mapThreeDS(d["threeDSecure"] as? [String: Any])
    return base
  }

  private static func mapOutcome(_ d: [String: Any]) -> [String: Any?] {
    let tdsRaw = d["threeDSecure"] as? [String: Any]
    let methodForm = (tdsRaw?["methodForm"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let params = tdsRaw?["params"] as? [String: Any]
    let acsUrl = (params?["acsURL"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let cReq = (params?["cReq"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

    if !methodForm.isEmpty || (!acsUrl.isEmpty && !cReq.isEmpty) {
      return [
        "type": "requires3DS",
        "paymentId": (d["paymentId"] as? NSNumber)?.int64Value ?? 0,
        "orderId": (d["orderId"] as? NSNumber)?.int64Value ?? 0,
        "status": d["status"] as? String ?? "in payment process",
        "threeDSecure": mapThreeDS(tdsRaw),
      ]
    }
    return [
      "type": "completed",
      "result": mapPaymentResult(d),
    ]
  }
}
