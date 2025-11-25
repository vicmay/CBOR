# Streaming I/O Guide

## Overview

Version 1.2.0 introduces **true streaming I/O** for both encoding and decoding CBOR data. This allows you to:

- Process large files without loading them entirely into memory
- Stream data over network connections (sockets, pipes)
- Encode data as it's generated (database queries, logs)
- Decode multiple CBOR values from a single stream

---

## Streaming Decode

### Basic Usage

```tcl
set fp [open "data.cbor" rb]
fconfigure $fp -translation binary

set dec [cbor::streamDecoderCreate $fp]

while {[cbor::streamHasMore dec]} {
    set value [cbor::streamDecodeNext dec]
    # Process value
    puts "Got: $value"
}

cbor::streamDecoderClose dec
close $fp
```

### API Reference

#### `cbor::streamDecoderCreate channel ?options?`

Creates a streaming decoder for a Tcl channel.

**Options:**
- `-preservetags 0|1` - Preserve tag information (default: 0)
- `-interprettags 0|1` - Interpret semantic tags (default: 0)
- `-buffersize N` - Buffer size in bytes (default: 4096)

**Returns:** Decoder handle (dict)

#### `cbor::streamDecodeNext decoderVar`

Decodes the next CBOR value from the stream.

**Parameters:**
- `decoderVar` - Variable name containing decoder handle

**Returns:** Decoded value

**Errors:**
- `"No more CBOR data in stream"` - Stream exhausted
- `"Incomplete CBOR data at end of stream"` - Truncated data

#### `cbor::streamHasMore decoderVar`

Checks if more CBOR data is available in the stream.

**Parameters:**
- `decoderVar` - Variable name containing decoder handle

**Returns:** 1 if more data available, 0 otherwise

**Note:** This function may read from the channel to peek ahead.

#### `cbor::streamDecoderClose decoderVar`

Cleans up decoder state. Does not close the channel.

**Parameters:**
- `decoderVar` - Variable name containing decoder handle

### Features

- **Incremental parsing** - Reads data in chunks as needed
- **Memory efficient** - Automatically trims consumed data
- **Multiple values** - Decode sequence of CBOR items
- **Indefinite-length** - Full support for streaming arrays/maps
- **Error handling** - Clean errors for incomplete/malformed data

### Examples

#### Large File Processing

```tcl
set fp [open "huge_dataset.cbor" rb]
fconfigure $fp -translation binary
set dec [cbor::streamDecoderCreate $fp -buffersize 8192]

set count 0
while {[cbor::streamHasMore dec]} {
    set record [cbor::streamDecodeNext dec]
    # Process record without loading entire file
    incr count
}

puts "Processed $count records"
cbor::streamDecoderClose dec
close $fp
```

#### Network Socket

```tcl
set sock [socket server.example.com 8080]
fconfigure $sock -translation binary -buffering none

set dec [cbor::streamDecoderCreate $sock]

# Read messages as they arrive
while {[cbor::streamHasMore dec]} {
    set message [cbor::streamDecodeNext dec]
    handleMessage $message
}

cbor::streamDecoderClose dec
close $sock
```

---

## Streaming Encode

### Basic Usage

```tcl
set fp [open "output.cbor" wb]
fconfigure $fp -translation binary

set enc [cbor::streamEncoderCreate $fp]

# Write individual values
cbor::streamEncodeValue enc 42
cbor::streamEncodeValue enc "hello" -type text

# Indefinite-length array
cbor::streamEncodeArrayStart enc -indefinite 1
cbor::streamEncodeArrayItem enc 1
cbor::streamEncodeArrayItem enc 2
cbor::streamEncodeArrayItem enc 3
cbor::streamEncodeBreak enc

cbor::streamEncoderClose enc
close $fp
```

### API Reference

#### `cbor::streamEncoderCreate channel`

Creates a streaming encoder for a Tcl channel.

**Parameters:**
- `channel` - Tcl channel opened for writing (binary mode)

**Returns:** Encoder handle (dict)

#### `cbor::streamEncodeValue encoderVar value ?options?`

Encodes a complete value to the stream.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle
- `value` - Value to encode
- `options` - Same as `cbor::encode` options (`-type`, `-tag`, etc.)

#### `cbor::streamEncodeArrayStart encoderVar -indefinite 1`

Starts an indefinite-length array.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle

**Note:** Currently only supports indefinite-length arrays. For definite arrays, use `streamEncodeValue`.

#### `cbor::streamEncodeArrayItem encoderVar value ?options?`

Encodes an item within an indefinite-length array.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle
- `value` - Item to encode
- `options` - Same as `cbor::encode` options

**Must be called between:** `streamEncodeArrayStart` and `streamEncodeBreak`

#### `cbor::streamEncodeMapStart encoderVar -indefinite 1`

Starts an indefinite-length map.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle

**Note:** Currently only supports indefinite-length maps. For definite maps, use `streamEncodeValue`.

#### `cbor::streamEncodeMapPair encoderVar key value ?options?`

Encodes a key-value pair within an indefinite-length map.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle
- `key` - Map key (encoded as text string)
- `value` - Map value
- `options` - Same as `cbor::encode` options (applied to value)

**Must be called between:** `streamEncodeMapStart` and `streamEncodeBreak`

#### `cbor::streamEncodeBreak encoderVar`

Closes an indefinite-length array or map.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle

**Errors:**
- `"streamEncodeBreak called outside of indefinite container"` - Not in a container
- `"streamEncodeBreak called in definite-length container"` - Wrong container type

#### `cbor::streamEncoderClose encoderVar`

Closes the encoder and verifies all containers are closed.

**Parameters:**
- `encoderVar` - Variable name containing encoder handle

**Errors:**
- `"Unclosed containers in stream encoder"` - Missing `streamEncodeBreak` calls

### Features

- **Direct channel writes** - No intermediate string building
- **Indefinite-length support** - Stream data without knowing size upfront
- **Nested structures** - Full support for nested indefinite containers
- **Error checking** - Validates container nesting and closure
- **Memory efficient** - Writes directly to channel

### Examples

#### Database Export

```tcl
set fp [open "users.cbor" wb]
fconfigure $fp -translation binary
set enc [cbor::streamEncoderCreate $fp]

# Start result set
cbor::streamEncodeMapStart enc -indefinite 1
cbor::streamEncodeMapPair enc "query" "SELECT * FROM users"

# Stream rows without knowing count
cbor::streamEncodeValue enc "rows" -type text
cbor::streamEncodeArrayStart enc -indefinite 1

set count 0
db eval "SELECT * FROM users" row {
    cbor::streamEncodeArrayItem enc [array get row]
    incr count
}

cbor::streamEncodeBreak enc  ;# End rows array
cbor::streamEncodeMapPair enc "count" $count
cbor::streamEncodeBreak enc  ;# End result map

cbor::streamEncoderClose enc
close $fp
```

#### Log Streaming

```tcl
set fp [open "application.log.cbor" wb]
fconfigure $fp -translation binary
set enc [cbor::streamEncoderCreate $fp]

cbor::streamEncodeArrayStart enc -indefinite 1

# Stream logs as they're generated
proc log {level message} {
    global enc
    set entry [dict create \
        timestamp [clock seconds] \
        level $level \
        message $message \
    ]
    cbor::streamEncodeArrayItem enc $entry
}

# Application runs...
log INFO "Application started"
log WARN "High memory usage"
log ERROR "Connection failed"

cbor::streamEncodeBreak enc
cbor::streamEncoderClose enc
close $fp
```

#### Network Streaming

```tcl
set sock [socket client.example.com 8080]
fconfigure $sock -translation binary -buffering none

set enc [cbor::streamEncoderCreate $sock]

# Send messages as they're generated
cbor::streamEncodeValue enc [dict create type "hello" version "1.0"]
cbor::streamEncodeValue enc [dict create type "data" payload $data]
cbor::streamEncodeValue enc [dict create type "bye"]

cbor::streamEncoderClose enc
close $sock
```

---

## Performance Characteristics

### Decode

- **Buffer size:** 4096 bytes default (configurable)
- **Memory overhead:** ~1-2x buffer size + decoder state (~200 bytes)
- **Buffer trimming:** Automatic when consumed > 1024 bytes
- **Tested:** 100-object nested structures, 1000-item arrays

### Encode

- **Memory overhead:** Encoder state (~100 bytes) + channel buffer
- **No string building:** Writes directly to channel
- **Tested:** 1000-item arrays, 50-row database exports, deeply nested structures

---

## Limitations

### Decode

- **Canonical encoding:** Not enforced during streaming decode
- **Validation:** Limited to structural validation (not semantic)

### Encode

- **Canonical encoding:** Not supported in streaming mode (requires buffering entire map)
- **Definite-length containers:** Must use `streamEncodeValue` for complete structures
- **Indefinite-length only:** `streamEncodeArrayStart`/`streamEncodeMapStart` require `-indefinite 1`

---

## Best Practices

### When to Use Streaming

**Use streaming decode when:**
- Files are larger than available memory (>100MB)
- Processing network streams (sockets, pipes)
- Need to start processing before all data arrives
- Decoding multiple top-level CBOR values

**Use streaming encode when:**
- Generating large datasets (database exports)
- Don't know collection size upfront
- Sending data over network as it's generated
- Want to minimize memory usage

### When NOT to Use Streaming

**Don't use streaming when:**
- Data fits comfortably in memory (<10MB)
- Need canonical encoding (requires buffering)
- Want to validate entire structure before processing
- Performance is critical (in-memory is faster)

### Tips

1. **Buffer size:** Increase for large files, decrease for low-latency networks
2. **Error handling:** Always wrap stream operations in `catch` blocks
3. **Channel mode:** Always use binary mode (`fconfigure $channel -translation binary`)
4. **Cleanup:** Always call `streamDecoderClose`/`streamEncoderClose` even on errors
5. **Testing:** Test with incomplete data to verify error handling

---

## Compatibility

- **Tcl version:** 8.5+
- **Channel types:** Files, sockets, pipes, any Tcl channel
- **CBOR features:** Full support except canonical encoding during streaming encode
- **Interoperability:** Compatible with all CBOR implementations

---

## See Also

- [README.md](README.md) - General usage and features
- [FEATURES.md](FEATURES.md) - Extended features documentation
- [USAGE.md](USAGE.md) - API reference
- [test_stream.tcl](test_stream.tcl) - Streaming decode tests
- [test_stream_encode.tcl](test_stream_encode.tcl) - Streaming encode tests
