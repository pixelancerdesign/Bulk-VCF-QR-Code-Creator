import Foundation

enum VCardBuilder {
    static func build(from c: Contact) -> String {
        var lines = ["BEGIN:VCARD", "VERSION:3.0"]

        let fullName = "\(c.firstName) \(c.lastName)".trimmingCharacters(in: .whitespaces)
        if !fullName.isEmpty {
            lines.append("FN:\(esc(fullName))")
            lines.append("N:\(esc(c.lastName));\(esc(c.firstName));;;")
        }
        if !c.company.isEmpty { lines.append("ORG:\(esc(c.company))") }
        if !c.title.isEmpty   { lines.append("TITLE:\(esc(c.title))") }

        // TEL / EMAIL / URL: no vCard escape sequences needed, but strip
        // any embedded newlines that would corrupt the line structure.
        if !c.phone.isEmpty   { lines.append("TEL;TYPE=WORK,VOICE:\(oneLine(c.phone))") }
        if !c.mobile.isEmpty  { lines.append("TEL;TYPE=CELL:\(oneLine(c.mobile))") }
        if !c.email.isEmpty   { lines.append("EMAIL:\(oneLine(c.email).lowercased())") }

        let addrParts = [c.address, c.city, c.state, c.zipCode, c.country]
        if addrParts.contains(where: { !$0.isEmpty }) {
            // All six components must go through esc() — country values like
            // "Korea, South" contain commas that would break the ADR structure.
            lines.append(
                "ADR;TYPE=WORK:;;\(esc(c.address));\(esc(c.city));\(esc(c.state));\(esc(c.zipCode));\(esc(c.country))"
            )
        }
        if !c.website.isEmpty { lines.append("URL:\(oneLine(c.website))") }

        lines.append("END:VCARD")

        // RFC 2426 §2.6: fold lines > 75 octets at UTF-8 character boundaries,
        // then join with CRLF. A trailing CRLF is required after END:VCARD.
        return lines.map(fold).joined(separator: "\r\n") + "\r\n"
    }

    // MARK: — RFC 2426 §2.6 escaping

    /// Escapes special characters for vCard text-type property values.
    ///
    /// Order matters: backslash is replaced first so the backslashes introduced
    /// by subsequent substitutions are not themselves double-escaped.
    private static func esc(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";",  with: "\\;")
            .replacingOccurrences(of: ",",  with: "\\,")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\n",   with: "\\n")
            .replacingOccurrences(of: "\r",   with: "\\n")
    }

    /// Strips embedded newlines from values where vCard uses no escape sequences
    /// (TEL, EMAIL, URL). A raw newline in these fields would inject a bogus
    /// content line and corrupt every property that follows it.
    private static func oneLine(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\r\n", with: "")
            .replacingOccurrences(of: "\n",   with: "")
            .replacingOccurrences(of: "\r",   with: "")
    }

    // MARK: — RFC 2426 §2.6 line folding

    /// Folds a content line so that no encoded run exceeds 75 octets.
    ///
    /// Multi-byte UTF-8 characters are never split across a fold boundary.
    /// Continuation lines begin with a single SPACE (counted toward the next
    /// line's 75-octet budget).
    private static func fold(_ line: String) -> String {
        let limit = 75
        var result      = ""
        var currentLine = ""
        var lineBytes   = 0

        for scalar in line.unicodeScalars {
            let ch        = String(scalar)
            let byteCount = ch.utf8.count

            if lineBytes + byteCount > limit, !currentLine.isEmpty {
                result      += currentLine + "\r\n "
                currentLine  = ch
                lineBytes    = 1 + byteCount   // 1 for the leading fold space
            } else {
                currentLine += ch
                lineBytes   += byteCount
            }
        }
        result += currentLine
        return result
    }
}
