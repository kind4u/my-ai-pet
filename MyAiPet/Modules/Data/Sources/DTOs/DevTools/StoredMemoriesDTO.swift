import Core
import Domain

enum StoredMemoriesDTO {
    static func toDomain(_ json: JSONValue) -> StoredMemories {
        func items(_ key: String) -> [StoredMemories.Item] {
            (json[key]?.arrayValue ?? []).compactMap { row in
                guard let content = row["content"]?.stringValue else { return nil }
                return StoredMemories.Item(
                    content: content,
                    happenedAt: ServerDateDTO.toDomain(row["happenedAt"]),
                    expiresAt: ServerDateDTO.toDomain(row["expiresAt"])
                )
            }
        }
        let pending = (json["pending"]?.arrayValue ?? []).compactMap { row -> StoredMemories.Pending? in
            guard let id = row["id"]?.stringValue else { return nil }
            return StoredMemories.Pending(
                id: id,
                startedAt: ServerDateDTO.toDomain(row["startedAt"]),
                messages: row["messages"]?.intValue ?? 0
            )
        }
        return StoredMemories(facts: items("facts"), events: items("events"), pending: pending)
    }
}
