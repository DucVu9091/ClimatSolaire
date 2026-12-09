//
//  CapableCache.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  Cache des réponses NASA POWER (éviter de répéter une requête déjà faite et le signaler à l'utilisateur).
//  Deux niveaux :
//   1. mémoire (NSCache) : très rapide, vidé quand l'application est tuée ou manque de mémoire ;
//   2. disque (dossier Caches de l'application) : survit au redémarrage de l'application.
//  Les données climatiques passées ne changent pas : pas besoin de date d'expiration.
//

import Foundation

final class CapableCache {

    // Instance partagée par toute l'application.
    // Utilisé par : CapableService (par défaut).
    static let shared = CapableCache()

    private let memory = NSCache<NSString, NSData>()
    private let directory: URL

    // `directory` permet aux tests d'utiliser un dossier temporaire.
    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            self.directory = caches.appendingPathComponent("NasaPower", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    // Renvoie les données enregistrées pour cette clé (mémoire, sinon disque), ou nil.
    // Utilisé par : CapableService.fetchParameter avant tout appel réseau.
    func data(for key: String) -> Data? {
        if let cached = memory.object(forKey: key as NSString) {
            return cached as Data
        }
        if let data = try? Data(contentsOf: fileURL(for: key)) {
            memory.setObject(data as NSData, forKey: key as NSString)   // on remonte en mémoire
            return data
        }
        return nil
    }

    // Enregistre une réponse en mémoire et sur disque.
    // Utilisé par : CapableService.fetchParameter après un téléchargement réussi.
    func store(_ data: Data, for key: String) {
        memory.setObject(data as NSData, forKey: key as NSString)
        try? data.write(to: fileURL(for: key), options: .atomic)
    }

    // Vide tout le cache (bouton dans l'écran Sources).
    // Utilisé par : SourcesView.
    func clear() {
        memory.removeAllObjects()
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    // Nom de fichier sûr à partir de la clé (on ne garde que lettres, chiffres, '-', '_' et '.').
    private func fileURL(for key: String) -> URL {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        let safe = String(key.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        return directory.appendingPathComponent(safe).appendingPathExtension("json")
    }
}

