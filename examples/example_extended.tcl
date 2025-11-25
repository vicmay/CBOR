#!/usr/bin/env tclsh
# Extended examples showcasing new CBOR features

# Add package to path
lappend auto_path [file dirname [info script]]
package require cbor

puts "=== CBOR Extended Features Examples ==="
puts ""

# Example 1: Tag encoding
puts "Example 1: Tag Encoding"
puts "-----------------------------------"
set timestamp [clock seconds]
set encoded [cbor::encode $timestamp -tag 1]
puts "Timestamp: $timestamp"
puts "Tagged (hex): [binary encode hex $encoded]"
puts "Decoded: [cbor::decode $encoded]"
puts ""

# Example 2: Semantic tag helpers
puts "Example 2: Semantic Tag Helpers"
puts "-----------------------------------"
set datetime "2024-11-22T17:43:00Z"
set encoded [cbor::encodeDateTime $datetime]
puts "DateTime: $datetime"
puts "Encoded (hex): [binary encode hex $encoded]"

set uri "https://example.com/api/data"
set encoded [cbor::encodeURI $uri]
puts "URI: $uri"
puts "Encoded (hex): [binary encode hex $encoded]"
puts ""

# Example 3: Tag preservation
puts "Example 3: Tag Preservation"
puts "-----------------------------------"
set value 42
set encoded [cbor::encode $value -tag 5]
puts "Original value: $value with tag 5"

set decoded [cbor::decode $encoded]
puts "Decoded (default): $decoded"

set decoded [cbor::decode $encoded -preservetags 1]
puts "Decoded (preserve tags): $decoded"
puts "  Tag: [dict get $decoded __tag__]"
puts "  Value: [dict get $decoded __value__]"
puts ""

# Example 4: Type hints
puts "Example 4: Type Hints"
puts "-----------------------------------"
set value "123"
puts "Value: $value (string)"

set asText [cbor::encode $value -type text]
puts "As text (hex): [binary encode hex $asText]"

set asInt [cbor::encode $value -type integer]
puts "As integer (hex): [binary encode hex $asInt]"
puts ""

# Example 5: Byte strings
puts "Example 5: Byte String Encoding"
puts "-----------------------------------"
set data "\x01\x02\x03\x04\x05"
set encoded [cbor::encodeBytes $data]
puts "Binary data: [binary encode hex $data]"
puts "Encoded (hex): [binary encode hex $encoded]"

# Using -binary flag
set text "hello"
set asBytes [cbor::encode $text -binary 1]
set asText [cbor::encode $text]
puts "Text as bytes: [binary encode hex $asBytes]"
puts "Text as text: [binary encode hex $asText]"
puts ""

# Example 6: Indefinite-length encoding
puts "Example 6: Indefinite-Length Encoding"
puts "-----------------------------------"
set array [list 1 2 3 4 5]
set definite [cbor::encodeArray $array]
set indefinite [cbor::encodeArray $array -indefinite 1]
puts "Array: $array"
puts "Definite length (hex): [binary encode hex $definite]"
puts "Indefinite length (hex): [binary encode hex $indefinite]"
puts "Size difference: [expr {[string length $definite] - [string length $indefinite]}] bytes"
puts ""

# Example 7: Canonical encoding
puts "Example 7: Canonical Encoding"
puts "-----------------------------------"
set dict [dict create "zebra" 1 "apple" 2 "banana" 3]
puts "Dictionary: $dict"

set normal [cbor::encode $dict]
puts "Normal encoding (hex): [binary encode hex $normal]"

set canonical [cbor::encode $dict -canonical 1]
puts "Canonical encoding (hex): [binary encode hex $canonical]"
puts "Note: Keys are sorted by encoded byte order"
puts ""

# Example 8: Diagnostic notation
puts "Example 8: Diagnostic Notation"
puts "-----------------------------------"
set complexData [dict create \
    "name" "Alice" \
    "age" 30 \
    "active" true \
    "scores" [list 95 87 92] \
]
set encoded [cbor::encode $complexData]
puts "Complex structure:"
puts "Diagnostic: [cbor::toDiagnostic $encoded]"
puts ""

# Example 9: Tagged complex structures
puts "Example 9: Tagged Complex Structures"
puts "-----------------------------------"
set userData [dict create \
    "id" 12345 \
    "name" "Bob" \
    "email" "bob@example.com" \
]
set encoded [cbor::encode $userData -tag 42]
puts "User data with custom tag 42:"
puts "Diagnostic: [cbor::toDiagnostic $encoded]"
puts ""

# Example 10: Self-describing CBOR
puts "Example 10: Self-Describing CBOR"
puts "-----------------------------------"
set data [list "hello" "world"]
set normal [cbor::encode $data]
set selfDesc [cbor::encodeSelfDescribe $data]

puts "Normal CBOR:"
puts "  Size: [cbor::sizeof $normal] bytes"
puts "  Self-describing: [cbor::isSelfDescribing $normal]"

puts "Self-describing CBOR:"
puts "  Size: [cbor::sizeof $selfDesc] bytes"
puts "  Self-describing: [cbor::isSelfDescribing $selfDesc]"
puts "  Hex: [binary encode hex $selfDesc]"
puts ""

# Example 11: Validation
puts "Example 11: CBOR Validation"
puts "-----------------------------------"
set validData [cbor::encode "test"]
set invalidData "not cbor data"

puts "Valid CBOR: [cbor::validate $validData]"
puts "Invalid data: [cbor::validate $invalidData]"
puts ""

# Example 12: Combining features
puts "Example 12: Combining Multiple Features"
puts "-----------------------------------"
set apiResponse [dict create \
    "status" "success" \
    "data" [list 1 2 3 4 5] \
    "timestamp" [clock seconds] \
]

# Encode with canonical ordering and self-describe tag
set encoded [cbor::encodeSelfDescribe $apiResponse]
set canonical [cbor::encode $apiResponse -canonical 1]

puts "API Response:"
puts "  Normal: [cbor::sizeof $encoded] bytes"
puts "  Canonical: [cbor::sizeof $canonical] bytes"
puts "  Diagnostic: [cbor::toDiagnostic $canonical]"
puts ""

# Example 13: Indefinite maps
puts "Example 13: Indefinite-Length Maps"
puts "-----------------------------------"
set config [dict create \
    "host" "localhost" \
    "port" 8080 \
    "debug" true \
]

set definiteMap [cbor::encodeMap $config]
set indefiniteMap [cbor::encodeMap $config -indefinite 1]

puts "Configuration map:"
puts "  Definite (hex): [binary encode hex $definiteMap]"
puts "  Indefinite (hex): [binary encode hex $indefiniteMap]"
puts "  Diagnostic (indef): [cbor::toDiagnostic $indefiniteMap]"
puts ""

# Example 14: Working with timestamps
puts "Example 14: Timestamp Encoding"
puts "-----------------------------------"
set now [clock seconds]
set dateString [clock format $now -format "%Y-%m-%dT%H:%M:%SZ" -gmt 1]

set epochEncoded [cbor::encodeEpoch $now]
set dateEncoded [cbor::encodeDateTime $dateString]

puts "Current time:"
puts "  Epoch: $now"
puts "  ISO 8601: $dateString"
puts "  Epoch encoded (hex): [binary encode hex $epochEncoded]"
puts "  Date encoded (hex): [binary encode hex $dateEncoded]"
puts "  Epoch diagnostic: [cbor::toDiagnostic $epochEncoded]"
puts "  Date diagnostic: [cbor::toDiagnostic $dateEncoded]"
puts ""

# Example 15: Nested tags
puts "Example 15: Nested Tagged Values"
puts "-----------------------------------"
set innerValue 42
set innerTagged [cbor::encode $innerValue -tag 1]
set outerTagged [cbor::encodeTag 2 $innerTagged]

puts "Nested tags (1 inside 2):"
puts "  Hex: [binary encode hex $outerTagged]"
puts "  Diagnostic: [cbor::toDiagnostic $outerTagged]"
puts ""

puts "=== Examples Complete ==="
