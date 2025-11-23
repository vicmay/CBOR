# Changelog

## Version 1.1.1 - JSON Conversion (2024-11-22)

### New Features

#### JSON Conversion
- **`cbor::toJSON`** - Convert CBOR to JSON format
  - Compact mode (default)
  - Pretty-print mode with configurable indentation
  - Proper JSON string escaping
  - Base64 encoding for byte strings
  - Special float handling (NaN/Infinity → `null`)
  - Tag stripping (only values converted)
  - Full support for all CBOR types

### Documentation
- Updated `README.md` with JSON conversion examples
- Updated `FEATURES.md` with JSON conversion section
- Updated `USAGE.md` with complete `toJSON` API reference
- Added `example_json.tcl` with practical examples

### Files Added
- `test_json.tcl` - JSON conversion test suite
- `example_json.tcl` - JSON conversion examples

## Version 1.1 - Extended Features (2024-11-22)

### New Features

#### Tag Support
- **`-tag` option** for `cbor::encode` - Wrap values with semantic tags
- **`-preservetags` option** for `cbor::decode` - Preserve tag information as dicts
- **`-interprettags` option** for `cbor::decode` - Interpret semantic tags
- **Semantic tag helpers:**
  - `cbor::encodeDateTime` - Tag 0 (RFC 3339 datetime)
  - `cbor::encodeEpoch` - Tag 1 (Unix timestamp)
  - `cbor::encodeURI` - Tag 32 (URI)
  - `cbor::encodeSelfDescribe` - Tag 55799 (self-describing CBOR)
- **`cbor::encodeTag`** - Wrap already-encoded values with tags
- **`cbor::encodeTagged`** - Encode and tag in one step

#### Type Control
- **`-type` option** for `cbor::encode` - Force specific encoding types
  - Supported types: integer, float, text, bytes, array, map, boolean, null
- **`-binary` option** for `cbor::encode` - Force byte string encoding
- **`cbor::encodeBytes`** - Explicitly encode as byte string (now exported)
- **`cbor::encodeText`** - Explicitly encode as text string (now exported)

#### Canonical Encoding
- **`-canonical` option** for `cbor::encode`, `cbor::encodeArray`, `cbor::encodeMap`
- Implements RFC 8949 §4.2 canonical encoding
- Sorts map keys by encoded byte order (length first, then lexicographic)
- Essential for cryptographic applications requiring deterministic encoding

#### Indefinite-Length Encoding
- **`-indefinite` option** for `cbor::encodeArray` and `cbor::encodeMap`
- Enables streaming-style encoding for large data structures
- Fully compatible with existing indefinite-length decoding

#### Diagnostic Notation
- **`cbor::toDiagnostic`** - Convert CBOR to human-readable format
- Follows RFC 8949 diagnostic notation specification
- Supports all CBOR types including tags and indefinite-length items
- Example output: `{"name": "Alice", "age": 30, "scores": [95, 87, 92]}`

#### Utility Functions
- **`cbor::validate`** - Validate CBOR binary data
- **`cbor::sizeof`** - Get size of CBOR data in bytes
- **`cbor::isSelfDescribing`** - Check for self-describing CBOR tag

### Improvements
- Enhanced `cbor::encode` to accept multiple options
- Enhanced `cbor::decode` to support tag handling options
- Updated `cbor::encodeArray` and `cbor::encodeMap` to support options
- Improved validation logic to check for complete data consumption
- Better error handling throughout

### API Changes (Backward Compatible)
- All existing code continues to work without modification
- New optional parameters use TCL's standard option syntax
- Default behavior unchanged for all existing functions

### Testing
- Added comprehensive test suite (`test_extended.tcl`) with 38 tests
- All original tests still pass (41 tests)
- Total test coverage: 79 tests, all passing
- Added extensive examples (`example_extended.tcl`)

### Documentation
- Updated `README.md` with extended features section
- Updated `USAGE.md` with complete API reference
- Added inline code documentation
- Created 15 detailed examples in `example_extended.tcl`

### Files Added
- `test_extended.tcl` - Extended feature test suite
- `example_extended.tcl` - Extended feature examples
- `CHANGELOG.md` - This file

### Files Modified
- `cbor.tcl` - Core implementation with all new features
- `README.md` - Updated documentation
- `USAGE.md` - Updated API reference

## Version 1.0 - Initial Release

### Features
- Complete CBOR encode/decode implementation
- Support for all major data types
- Pure TCL implementation
- Comprehensive test suite
- RFC 8949 compliant
