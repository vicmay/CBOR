# CBOR Extended Features Quick Reference

## Tag Support

### Encoding with Tags

```tcl
# Generic tag encoding
cbor::encode $value -tag 42

# Semantic tag helpers
cbor::encodeDateTime "2024-11-22T17:43:00Z"  # Tag 0
cbor::encodeEpoch [clock seconds]             # Tag 1
cbor::encodeURI "https://example.com"         # Tag 32
cbor::encodeSelfDescribe $data                # Tag 55799

# Manual tag wrapping
cbor::encodeTag 5 $alreadyEncoded
cbor::encodeTagged 5 $value
```

### Decoding with Tags

```tcl
# Default: strip tags
cbor::decode $data

# Preserve tag information
set tagged [cbor::decode $data -preservetags 1]
puts [dict get $tagged __tag__]
puts [dict get $tagged __value__]

# Interpret semantic tags
cbor::decode $data -interprettags 1
```

### Common Semantic Tags (RFC 8949)

| Tag | Meaning | Helper Function |
|-----|---------|-----------------|
| 0 | RFC 3339 datetime string | `cbor::encodeDateTime` |
| 1 | Epoch-based datetime | `cbor::encodeEpoch` |
| 2 | Positive bignum | - |
| 3 | Negative bignum | - |
| 21 | Base64url encoding | - |
| 22 | Base64 encoding | - |
| 23 | Base16 encoding | - |
| 32 | URI | `cbor::encodeURI` |
| 33 | Base64url | - |
| 34 | Base64 | - |
| 55799 | Self-describe CBOR | `cbor::encodeSelfDescribe` |

## Type Control

### Force Specific Types

```tcl
# Force text encoding (prevents integer detection)
cbor::encode "123" -type text

# Force float encoding
cbor::encode 1.0 -type float

# Force byte string
cbor::encode $data -binary 1
cbor::encodeBytes $data

# Explicit text string
cbor::encodeText $string

# Supported types: integer, float, text, bytes, array, map, boolean, null
```

## Canonical Encoding

### Deterministic Encoding for Cryptography

```tcl
# Canonical encoding (RFC 8949 §4.2)
cbor::encode $dict -canonical 1
cbor::encodeMap $dict -canonical 1
cbor::encodeArray $list -canonical 1

# Features:
# - Map keys sorted by encoded byte order
# - Shortest possible encoding
# - Deterministic output
```

### Use Cases
- Digital signatures
- Hash computation
- Cryptographic verification
- Reproducible builds

## Indefinite-Length Encoding

### Streaming Support

```tcl
# Indefinite-length array
cbor::encodeArray $list -indefinite 1

# Indefinite-length map
cbor::encodeMap $dict -indefinite 1

# Decoding is automatic
set decoded [cbor::decode $indefiniteData]
```

### Benefits
- Stream processing
- Unknown length data
- Incremental encoding
- Memory efficiency for large structures

## Diagnostic Notation

### Human-Readable CBOR

```tcl
set encoded [cbor::encode $data]
puts [cbor::toDiagnostic $encoded]
```

### Example Output

```
# Integer
42

# String
"hello"

# Array
[1, 2, 3]

# Map
{"name": "Alice", "age": 30}

# Tagged value
1(1700000000)

# Indefinite array
[_ 1, 2, 3]

# Indefinite map
{_ "a": 1, "b": 2}

# Byte string
h'0102030405'
```

## JSON Conversion

### Convert CBOR to JSON

```tcl
# Basic conversion
set encoded [cbor::encodeMap [dict create "name" "Alice" "age" 30]]
puts [cbor::toJSON $encoded]
# Output: {"name":"Alice","age":30}

# Pretty-printed
puts [cbor::toJSON $encoded -pretty 1]
# Output:
# {
#   "name": "Alice",
#   "age": 30
# }

# Custom indentation
puts [cbor::toJSON $encoded -pretty 1 -indent 4]
```

### Type Conversions

| CBOR Type | JSON Output | Notes |
|-----------|-------------|-------|
| Integer | Number | Direct conversion |
| Float | Number | NaN/Infinity → `null` |
| Text string | String | Properly escaped |
| Byte string | String | Base64 encoded |
| Array | Array | `[...]` |
| Map | Object | `{...}` |
| Boolean | `true`/`false` | Direct conversion |
| Null | `null` | Direct conversion |
| Undefined | `null` | No undefined in JSON |
| Tags | Stripped | Only value converted |

### Features

- **Compact or pretty-printed output**
- **Proper JSON escaping** - Handles `\n`, `\t`, `\"`, control characters
- **Base64 encoding for binary data**
- **Special float handling** - NaN and Infinity become `null`
- **Tag stripping** - Tags are removed, only values converted
- **Configurable indentation** - Default 2 spaces, customizable

## Utility Functions

### Validation

```tcl
if {[cbor::validate $data]} {
    puts "Valid CBOR"
} else {
    puts "Invalid CBOR"
}
```

### Size Calculation

```tcl
set size [cbor::sizeof $encoded]
puts "CBOR data is $size bytes"
```

### Self-Describing Check

```tcl
if {[cbor::isSelfDescribing $data]} {
    puts "This is self-describing CBOR"
}
```

## Combining Features

### Multiple Options

```tcl
# Canonical encoding with tag
cbor::encode $dict -canonical 1 -tag 42

# Type hint with tag
cbor::encode "123" -type text -tag 32

# Indefinite with canonical (for array items)
cbor::encodeArray $list -indefinite 1 -canonical 1
```

### Complex Example

```tcl
# Create API response with all features
set response [dict create \
    "timestamp" [clock seconds] \
    "data" [list 1 2 3 4 5] \
    "status" "success" \
]

# Encode with canonical ordering and self-describe
set encoded [cbor::encodeSelfDescribe $response]
set canonical [cbor::encode $response -canonical 1]

# Validate and inspect
puts "Valid: [cbor::validate $encoded]"
puts "Size: [cbor::sizeof $encoded] bytes"
puts "Self-describing: [cbor::isSelfDescribing $encoded]"
puts "Diagnostic: [cbor::toDiagnostic $canonical]"

# Decode with tag preservation
set decoded [cbor::decode $encoded -preservetags 1]
if {[dict exists $decoded __tag__]} {
    puts "Tag: [dict get $decoded __tag__]"
}
```

## Performance Tips

1. **Use canonical encoding only when needed** - It's slower due to sorting
2. **Indefinite-length for streaming** - Better for large unknown-size data
3. **Type hints avoid detection** - Faster when you know the type
4. **Validate before decode** - Catch errors early
5. **Cache encoded results** - Encoding is more expensive than decoding

## Migration from 1.0 to 1.1

All existing code works without changes:

```tcl
# Version 1.0 code (still works)
set encoded [cbor::encode $value]
set decoded [cbor::decode $encoded]

# Version 1.1 enhancements (optional)
set encoded [cbor::encode $value -tag 1 -canonical 1]
set decoded [cbor::decode $encoded -preservetags 1]
puts [cbor::toDiagnostic $encoded]
```

## Testing

```bash
# Run basic tests
tclsh test.tcl

# Run extended feature tests
tclsh test_extended.tcl

# Run examples
tclsh example.tcl
tclsh example_extended.tcl
```

## Further Reading

- [RFC 8949 - CBOR Specification](https://www.rfc-editor.org/rfc/rfc8949.html)
- [CBOR Tag Registry](https://www.iana.org/assignments/cbor-tags/cbor-tags.xhtml)
- See `USAGE.md` for complete API reference
- See `README.md` for general documentation
- See `CHANGELOG.md` for version history
