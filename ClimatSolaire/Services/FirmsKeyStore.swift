//
//  FirmsKeyStore.swift
//  ClimatSolaire
//
//  Où trouver la clé NASA FIRMS (MAP_KEY) sans jamais l'écrire dans le dépôt Git :
//   1. le trousseau iOS (Keychain), si l'utilisateur l'a saisie dans l'application (prioritaire) ;
//   2. sinon l'Info.plist (clé FIRMS_MAP_KEY = $(FIRMS_MAP_KEY)), remplie par Secrets.xcconfig (ignoré par Git).
//

import Foundation
import Security

struct FirmsKeyStore {

    private let service = "ClimatSolaire"
    private let account = "FIRMS_MAP_KEY"

    /// Clé à utiliser, ou nil si aucune n'est configurée.
    /// Utilisé par : FirmsService.fetchDetections, FiresViewModel (afficher ou non le champ de saisie).
    func currentKey() -> String? {
        if let saved = keychainKey() {
            return saved
        }
        if let plistKey = Bundle.main.object(forInfoDictionaryKey: AppConfig.firmsInfoPlistKey) as? String {
            let trimmed = plistKey.trimmingCharacters(in: .whitespaces)
            // On ignore une variable non remplacée « $(FIRMS_MAP_KEY) » ou la valeur d'exemple.
            if !trimmed.isEmpty, !trimmed.hasPrefix("$("), !trimmed.hasPrefix("REMPLACEZ") {
                return trimmed
            }
        }
        return nil
    }

    /// Enregistre la clé saisie par l'utilisateur dans le trousseau (remplace l'ancienne).
    /// Utilisé par : FiresViewModel.saveKey.
    func save(_ key: String) {
        delete()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(key.utf8)
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    /// Supprime la clé du trousseau.
    /// Utilisé par : save (remplacement), FiresViewModel.forgetKey.
    func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    /// Lit la clé dans le trousseau.
    private func keychainKey() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty else { return nil }
        return key
    }
}
