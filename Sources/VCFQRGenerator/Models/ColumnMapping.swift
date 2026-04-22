import Foundation

// Matches the Business Cards Excel Template column layout.
// Column A is a group label and is intentionally skipped.
struct ColumnMapping: Equatable, Sendable {
    var firstName: String = "B"
    var lastName:  String = "C"
    var company:   String = "D"
    var title:     String = "E"
    var phone:     String = "F"
    var mobile:    String = "G"
    var email:     String = "H"
    var address:   String = "I"
    var city:      String = "J"
    var state:     String = "K"
    var zipCode:   String = "L"
    var country:   String = "M"
    var website:   String = "N"

    static let `default` = ColumnMapping()

    // Ordered field definitions used to render the mapping grid in the UI.
    static let fields: [(label: String, key: WritableKeyPath<ColumnMapping, String>)] = [
        ("First Name", \.firstName),
        ("Last Name",  \.lastName),
        ("Company",    \.company),
        ("Title",      \.title),
        ("Phone",      \.phone),
        ("Mobile",     \.mobile),
        ("Email",      \.email),
        ("Address",    \.address),
        ("City",       \.city),
        ("State",      \.state),
        ("Zip Code",   \.zipCode),
        ("Country",    \.country),
        ("Website",    \.website),
    ]
}
