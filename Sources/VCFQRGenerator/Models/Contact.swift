import Foundation

struct Contact: Identifiable, Sendable {
    let id = UUID()
    var firstName: String = ""
    var lastName:  String = ""
    var company:   String = ""
    var title:     String = ""
    var phone:     String = ""
    var mobile:    String = ""
    var email:     String = ""
    var address:   String = ""
    var city:      String = ""
    var state:     String = ""
    var zipCode:   String = ""
    var country:   String = ""
    var website:   String = ""

    var displayName: String {
        let name = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { return name }
        if !company.isEmpty { return company }
        return "Unknown"
    }

    var hasData: Bool {
        [firstName, lastName, company, email, phone, mobile]
            .contains { !$0.isEmpty }
    }
}
