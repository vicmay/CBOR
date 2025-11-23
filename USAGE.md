# Quick Start Guide

## Installation

Add the CBOR package directory to your TCL `auto_path`:

```tcl
lappend auto_path /path/to/CBOR
package require cbor
```

## Basic Usage

### Encoding

```tcl
# Encode any TCL value
set encoded [cbor::encode $value]
```

### Decoding

```tcl
# Decode CBOR binary data
set decoded [cbor::decode $encoded]
```

## Common Patterns

### Working with Files

```tcl
# Save to file
set data [dict create "key" "value"]
set encoded [cbor::encode $data]
set fp [open "data.cbor" wb]
puts -nonewline $fp $encoded
close $fp

# Load from file
set fp [open "data.cbor" rb]
set encoded [read $fp]
close $fp
set data [cbor::decode $encoded]
```

### Empty Collections

Due to TCL limitations where empty string, empty list, and empty dict are all represented as `""`, use explicit functions for empty collections:

```tcl
# Empty array
set encoded [cbor::encodeArray [list]]

# Empty map
set encoded [cbor::encodeMap [dict create]]
```

### Type Detection

The package automatically detects types:
- Integers: `42`, `-100`
- Floats: `3.14`, `-2.5`
- Strings: `"hello"`, `"world"`
- Booleans: `true`, `false`
- Null: `null`
- Arrays: `[list 1 2 3]`
- Maps: `[dict create "key" "value"]`

## Running Tests

```bash
tclsh test.tcl
```

## Running Examples

```bash
tclsh example.tcl
```

## API Reference

### Core Functions

#### `cbor::encode value ?options?`
Encodes a TCL value to CBOR binary format.

**Options:**
- `-tag N` - Wrap value with semantic tag N
- `-type TYPE` - Force specific type (integer, float, text, bytes, array, map, boolean, null)
- `-binary 1` - Encode as byte string instead of text string
- `-canonical 1` - Use canonical encoding (sorted map keys)

**Examples:**
```tcl
cbor::encode 42
cbor::encode "text" -tag 32
cbor::encode "123" -type text
cbor::encode $data -binary 1
cbor::encode $dict -canonical 1
```

#### `cbor::decode data ?options?`
Decodes CBOR binary data to a TCL value.

**Options:**
- `-preservetags 1` - Return tags as `{__tag__ N __value__ V}` dicts
- `-interprettags 1` - Interpret semantic tags (e.g., datetime)

**Examples:**
```tcl
cbor::decode $data
cbor::decode $data -preservetags 1
cbor::decode $data -interprettags 1
```

### Array and Map Functions

#### `cbor::encodeArray list ?options?`
Explicitly encodes a list as a CBOR array.

**Options:**
- `-indefinite 1` - Use indefinite-length encoding
- `-canonical 1` - Use canonical encoding

#### `cbor::encodeMap dict ?options?`
Explicitly encodes a dict as a CBOR map.

**Options:**
- `-indefinite 1` - Use indefinite-length encoding
- `-canonical 1` - Use canonical encoding (sorted keys)

### Byte String Functions

#### `cbor::encodeBytes data`
Explicitly encodes data as a CBOR byte string.

#### `cbor::encodeText text`
Explicitly encodes text as a CBOR text string.

### Tag Functions

#### `cbor::encodeTag tag value`
Wraps an already-encoded value with a tag.

#### `cbor::encodeTagged tag value`
Encodes a value and wraps it with a tag.

#### `cbor::encodeDateTime dateString`
Encodes an RFC 3339 datetime string with tag 0.

#### `cbor::encodeEpoch timestamp`
Encodes a Unix epoch timestamp with tag 1.

#### `cbor::encodeURI uri`
Encodes a URI with tag 32.

#### `cbor::encodeSelfDescribe value`
Encodes a value with self-describing CBOR tag 55799.

### Utility Functions

#### `cbor::toDiagnostic data`
Converts CBOR binary data to human-readable diagnostic notation.

**Syntax:**
```tcl
cbor::toDiagnostic data
```

**Parameters:**
- `data` - CBOR binary data

**Returns:**
- String in diagnostic notation format

**Example:**
```tcl
set encoded [cbor::encode [dict create "a" 1 "b" [list 2 3]]]
puts [cbor::toDiagnostic $encoded]
# Output: {"a": 1, "b": [2, 3]}
```

#### `cbor::toJSON data ?-pretty 0|1? ?-indent N?`
Convert CBOR binary data to JSON format.

**Syntax:**
```tcl
cbor::toJSON data ?-pretty 0|1? ?-indent N?
```

**Parameters:**
- `data` - CBOR binary data

**Options:**
- `-pretty 0|1` - Enable pretty-printing (default: 0)
- `-indent N` - Number of spaces for indentation (default: 2)

**Returns:**
- String in JSON format

**Type Conversions:**
- Integers → JSON numbers
- Floats → JSON numbers (NaN/Infinity → `null`)
- Text strings → JSON strings (properly escaped)
- Byte strings → Base64-encoded JSON strings
- Arrays → JSON arrays
- Maps → JSON objects
- Booleans → JSON `true`/`false`
- Null → JSON `null`
- Undefined → JSON `null`
- Tags → Stripped (only value converted)

**Examples:**
```tcl
# Compact JSON
set encoded [cbor::encodeMap [dict create "name" "Alice" "age" 30]]
puts [cbor::toJSON $encoded]
# Output: {"name":"Alice","age":30}

# Pretty-printed JSON
puts [cbor::toJSON $encoded -pretty 1]
# Output:
# {
#   "name": "Alice",
#   "age": 30
# }

# Custom indentation
puts [cbor::toJSON $encoded -pretty 1 -indent 4]

# Binary data (base64 encoded)
set binary [binary format H* "deadbeef"]
set encoded [cbor::encodeBytes $binary]
puts [cbor::toJSON $encoded]
# Output: "3q2+7w=="

# Tagged values (tags stripped)
set datetime [cbor::encodeDateTime "2024-11-22T22:00:00Z"]
puts [cbor::toJSON $datetime]
# Output: "2024-11-22T22:00:00Z"
```

#### `cbor::validate data`
Validates if data is valid CBOR. Returns 1 if valid, 0 if invalid.

#### `cbor::sizeof data`
Returns the size of CBOR data in bytes.

#### `cbor::isSelfDescribing data`
Checks if CBOR data has the self-describing tag. Returns 1 or 0.

## Supported Types

✓ Integers (positive and negative, up to 64-bit)  
✓ Floating-point numbers (single and double precision)  
✓ Text strings (UTF-8)  
✓ Byte strings  
✓ Arrays (lists)  
✓ Maps (dictionaries)  
✓ Booleans  
✓ Null values  
✓ Nested structures  

## Extended Features

### Tag Support

CBOR tags provide semantic meaning to values:

```tcl
# Encode with tags
set tagged [cbor::encode $value -tag 1]

# Semantic tag helpers
set datetime [cbor::encodeDateTime "2024-11-22T17:43:00Z"]
set epoch [cbor::encodeEpoch [clock seconds]]
set uri [cbor::encodeURI "https://example.com"]

# Preserve tags when decoding
set decoded [cbor::decode $data -preservetags 1]
puts "Tag: [dict get $decoded __tag__]"
puts "Value: [dict get $decoded __value__]"
```

### Type Hints

Force specific encoding types:

```tcl
# Force "123" to be encoded as text, not integer
set text [cbor::encode "123" -type text]

# Force 1.0 to be encoded as float
set float [cbor::encode 1.0 -type float]

# Encode as byte string
set bytes [cbor::encode $data -binary 1]
```

### Canonical Encoding

For cryptographic applications requiring deterministic encoding:

```tcl
# Canonical encoding sorts map keys
set canonical [cbor::encode $dict -canonical 1]
```

### Indefinite-Length Encoding

For streaming applications:

```tcl
# Indefinite-length array
set stream [cbor::encodeArray $bigList -indefinite 1]

# Indefinite-length map
set stream [cbor::encodeMap $bigDict -indefinite 1]
```

### Diagnostic Notation

Human-readable CBOR representation:

```tcl
set encoded [cbor::encode [dict create "a" 1 "b" [list 2 3]]]
puts [cbor::toDiagnostic $encoded]
# Output: {"a": 1, "b": [2, 3]}
```

### Self-Describing CBOR

Add magic tag for CBOR identification:

```tcl
set selfDesc [cbor::encodeSelfDescribe $data]
if {[cbor::isSelfDescribing $selfDesc]} {
    puts "This is CBOR data!"
}
```

## Notes

- **Pure TCL**: No compilation required
- **RFC 8949 Compliant**: Follows official CBOR specification
- **Portable**: Works on any TCL 8.5+ installation
- **Tested**: Comprehensive test suite included
- **Extended**: Full tag support, canonical encoding, diagnostic notation
