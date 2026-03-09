import SwiftData
import Foundation

// MARK: - Schema V1

enum SchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            UserPreferences.self,
            FavoriteConversion.self,
            ConversionHistory.self,
            CachedExchangeRate.self,
            RateAlert.self,
            UsageFrequency.self,
        ]
    }
}

// MARK: - Migration Plan

enum KanvertaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }

    static var stages: [MigrationStage] {
        // When adding SchemaV2, add migration stages here:
        // .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)
        []
    }
}
