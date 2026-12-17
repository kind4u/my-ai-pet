import IssueReporting

public struct UnimplementedFailure: Error {}

func unimplementedFailure(
    _ name: String,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
) -> UnimplementedFailure {
    reportIssue("Unimplemented: \(name)", fileID: fileID, filePath: filePath, line: line, column: column)
    return UnimplementedFailure()
}
