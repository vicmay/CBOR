# cbor.tcl - Pure TCL implementation of CBOR (RFC 8949)
# Concise Binary Object Representation
#
# Package: cbor
# Version: 1.2.0
# Extended features: Tags, canonical encoding, diagnostic notation, JSON conversion, streaming I/O

package provide cbor 1.2.0

namespace eval ::cbor {
    namespace export encode decode encodeArray encodeMap encodeBytes encodeText \
        encodeTag encodeTagged encodeDateTime encodeEpoch encodeURI encodeSelfDescribe \
        toDiagnostic validate sizeof isSelfDescribing
    
    # CBOR Major Types
    variable MAJOR_UINT 0      ;# Unsigned integer
    variable MAJOR_NINT 1      ;# Negative integer
    variable MAJOR_BYTES 2     ;# Byte string
    variable MAJOR_TEXT 3      ;# Text string
    variable MAJOR_ARRAY 4     ;# Array
    variable MAJOR_MAP 5       ;# Map
    variable MAJOR_TAG 6       ;# Semantic tag
    variable MAJOR_SIMPLE 7    ;# Simple values and floats
    
    # Additional Information values
    variable AI_UINT8 24
    variable AI_UINT16 25
    variable AI_UINT32 26
    variable AI_UINT64 27
    variable AI_INDEFINITE 31
    
    # Simple values
    variable SIMPLE_FALSE 20
    variable SIMPLE_TRUE 21
    variable SIMPLE_NULL 22
    variable SIMPLE_UNDEFINED 23
}

# Encode a TCL value to CBOR binary format
proc ::cbor::encode {value args} {
    variable MAJOR_UINT
    variable MAJOR_NINT
    variable MAJOR_TEXT
    variable MAJOR_ARRAY
    variable MAJOR_MAP
    variable MAJOR_SIMPLE
    variable SIMPLE_FALSE
    variable SIMPLE_TRUE
    variable SIMPLE_NULL
    
    # Parse options
    array set opts {-tag "" -type "" -binary 0 -canonical 0}
    array set opts $args
    
    # Encode the value based on options
    if {$opts(-type) ne ""} {
        set encoded [encodeWithType $value $opts(-type) $opts(-canonical)]
    } elseif {$opts(-binary)} {
        set encoded [encodeBytes $value]
    } else {
        # Detect type and encode accordingly
        set type [detectType $value]
        
        switch -exact -- $type {
            "null" {
                set encoded [encodeSimple $SIMPLE_NULL]
            }
            "boolean" {
                if {$value} {
                    set encoded [encodeSimple $SIMPLE_TRUE]
                } else {
                    set encoded [encodeSimple $SIMPLE_FALSE]
                }
            }
            "integer" {
                set encoded [encodeInteger $value]
            }
            "float" {
                set encoded [encodeFloat $value]
            }
            "string" {
                set encoded [encodeText $value]
            }
            "list" {
                set encoded [encodeArray $value -canonical $opts(-canonical)]
            }
            "dict" {
                set encoded [encodeMap $value -canonical $opts(-canonical)]
            }
            default {
                # Default to text string
                set encoded [encodeText $value]
            }
        }
    }
    
    # If tag specified, wrap in tag
    if {$opts(-tag) ne ""} {
        return [encodeTag $opts(-tag) $encoded]
    }
    
    return $encoded
}

# Decode CBOR binary format to TCL value
proc ::cbor::decode {data args} {
    array set opts {-preservetags 0 -interprettags 0}
    array set opts $args
    
    set pos 0
    set result [decodeValue data pos $opts(-preservetags) $opts(-interprettags)]
    return $result
}

# Detect the type of a TCL value
proc ::cbor::detectType {value} {
    # Check for null (only the literal "null")
    if {$value eq "null"} {
        return "null"
    }
    
    # Check for boolean
    if {$value eq "true" || $value eq "false"} {
        return "boolean"
    }
    
    # Check for empty string - in TCL, empty string, empty list, and empty dict
    # are all represented as "". We can't distinguish them, so we need to
    # default to one. We'll default to empty string for "" literal.
    # Note: This is a limitation of pure TCL - users should use explicit
    # encode functions if they need to encode empty collections.
    if {$value eq ""} {
        return "string"
    }
    
    # Check for integer
    if {[string is integer -strict $value]} {
        return "integer"
    }
    
    # Check for float
    if {[string is double -strict $value]} {
        return "float"
    }
    
    # Check for dict (even number of elements and valid dict)
    # A dict should have string keys and be a valid dict structure
    if {[llength $value] > 0 && [llength $value] % 2 == 0} {
        if {![catch {dict size $value}]} {
            # Additional check: if all keys are strings (not pure numbers)
            # and it's a proper dict, treat as dict
            set isDict 1
            set hasStringKey 0
            foreach {key val} $value {
                if {![string is integer -strict $key] && ![string is double -strict $key]} {
                    set hasStringKey 1
                }
            }
            # Only treat as dict if it has at least one non-numeric key
            if {$hasStringKey} {
                return "dict"
            }
        }
    }
    
    # Check for list (more than one element or looks like a list)
    if {[llength $value] > 1} {
        return "list"
    }
    
    # Check if it's an empty list
    if {[llength $value] == 0 && [catch {dict size $value}]} {
        return "list"
    }
    
    # Default to string
    return "string"
}

# Encode an integer value
proc ::cbor::encodeInteger {value} {
    variable MAJOR_UINT
    variable MAJOR_NINT
    
    if {$value >= 0} {
        return [encodeUnsigned $MAJOR_UINT $value]
    } else {
        # Negative integers: encoded as -1 - value
        set encoded [expr {-1 - $value}]
        return [encodeUnsigned $MAJOR_NINT $encoded]
    }
}

# Encode an unsigned integer with major type
proc ::cbor::encodeUnsigned {majorType value} {
    variable AI_UINT8
    variable AI_UINT16
    variable AI_UINT32
    variable AI_UINT64
    
    set major [expr {$majorType << 5}]
    
    if {$value < 24} {
        # Encode in initial byte
        return [binary format c [expr {$major | $value}]]
    } elseif {$value < 256} {
        # 1-byte uint8 follows
        return [binary format cc [expr {$major | $AI_UINT8}] $value]
    } elseif {$value < 65536} {
        # 2-byte uint16 follows
        return [binary format cS [expr {$major | $AI_UINT16}] $value]
    } elseif {$value < 4294967296} {
        # 4-byte uint32 follows
        return [binary format cI [expr {$major | $AI_UINT32}] $value]
    } else {
        # 8-byte uint64 follows
        return [binary format cW [expr {$major | $AI_UINT64}] $value]
    }
}

# Encode a text string
proc ::cbor::encodeText {text} {
    variable MAJOR_TEXT
    
    set bytes [encoding convertto utf-8 $text]
    set length [string length $bytes]
    set header [encodeUnsigned $MAJOR_TEXT $length]
    
    return "${header}${bytes}"
}

# Encode a byte string
proc ::cbor::encodeBytes {bytes} {
    variable MAJOR_BYTES
    
    set length [string length $bytes]
    set header [encodeUnsigned $MAJOR_BYTES $length]
    
    return "${header}${bytes}"
}

# Encode an array (list)
proc ::cbor::encodeArray {list args} {
    variable MAJOR_ARRAY
    variable AI_INDEFINITE
    
    array set opts {-indefinite 0 -canonical 0}
    array set opts $args
    
    if {$opts(-indefinite)} {
        # Indefinite-length array
        set major [expr {$MAJOR_ARRAY << 5}]
        set result [binary format c [expr {$major | $AI_INDEFINITE}]]
        
        foreach item $list {
            if {$opts(-canonical)} {
                append result [encode $item -canonical 1]
            } else {
                append result [encode $item]
            }
        }
        
        # Add break marker (0xff)
        append result [binary format c 0xff]
        return $result
    } else {
        # Definite-length array
        set length [llength $list]
        set result [encodeUnsigned $MAJOR_ARRAY $length]
        
        foreach item $list {
            if {$opts(-canonical)} {
                append result [encode $item -canonical 1]
            } else {
                append result [encode $item]
            }
        }
        
        return $result
    }
}

# Encode a map (dict)
proc ::cbor::encodeMap {dict args} {
    variable MAJOR_MAP
    variable AI_INDEFINITE
    
    array set opts {-indefinite 0 -canonical 0}
    array set opts $args
    
    if {$opts(-canonical)} {
        # RFC 8949 §4.2: Sort keys by encoded byte order
        set encodedPairs [list]
        dict for {key value} $dict {
            set encKey [encode $key]
            set encVal [encode $value -canonical 1]
            lappend encodedPairs [list $encKey $encVal]
        }
        
        # Sort by encoded key bytes (lexicographic)
        set sortedPairs [lsort -command ::cbor::compareBytes $encodedPairs]
        
        set length [llength $sortedPairs]
        set result [encodeUnsigned $MAJOR_MAP $length]
        
        foreach pair $sortedPairs {
            lassign $pair encKey encVal
            append result $encKey $encVal
        }
        
        return $result
    } elseif {$opts(-indefinite)} {
        # Indefinite-length map
        set major [expr {$MAJOR_MAP << 5}]
        set result [binary format c [expr {$major | $AI_INDEFINITE}]]
        
        dict for {key value} $dict {
            append result [encode $key]
            append result [encode $value]
        }
        
        # Add break marker (0xff)
        append result [binary format c 0xff]
        return $result
    } else {
        # Definite-length map
        set length [expr {[dict size $dict]}]
        set result [encodeUnsigned $MAJOR_MAP $length]
        
        dict for {key value} $dict {
            append result [encode $key]
            append result [encode $value]
        }
        
        return $result
    }
}

# Encode a simple value
proc ::cbor::encodeSimple {value} {
    variable MAJOR_SIMPLE
    
    set major [expr {$MAJOR_SIMPLE << 5}]
    return [binary format c [expr {$major | $value}]]
}

# Encode a float (double precision)
proc ::cbor::encodeFloat {value} {
    variable MAJOR_SIMPLE
    variable AI_UINT32
    variable AI_UINT64
    
    set major [expr {$MAJOR_SIMPLE << 5}]
    
    # Use double precision (8 bytes) - additional info 27
    return [binary format cQ [expr {$major | $AI_UINT64}] $value]
}

# Decode a CBOR value from binary data
proc ::cbor::decodeValue {dataVar posVar {preserveTags 0} {interpretTags 0}} {
    upvar $dataVar data
    upvar $posVar pos
    
    variable MAJOR_UINT
    variable MAJOR_NINT
    variable MAJOR_BYTES
    variable MAJOR_TEXT
    variable MAJOR_ARRAY
    variable MAJOR_MAP
    variable MAJOR_TAG
    variable MAJOR_SIMPLE
    
    # Read initial byte
    requireBytes data pos 1
    binary scan [string index $data $pos] cu initialByte
    incr pos
    
    set majorType [expr {($initialByte >> 5) & 0x07}]
    set additionalInfo [expr {$initialByte & 0x1f}]
    
    # For major type 7 (simple/float), additional info is the format, not a length
    # So we don't call readArgument for it
    if {$majorType != 7} {
        set argument [readArgument data pos $additionalInfo]
    }
    
    switch -exact -- $majorType {
        0 {
            # Unsigned integer
            return $argument
        }
        1 {
            # Negative integer
            return [expr {-1 - $argument}]
        }
        2 {
            # Byte string
            return [readBytes data pos $argument]
        }
        3 {
            # Text string
            set bytes [readBytes data pos $argument]
            return [encoding convertfrom utf-8 $bytes]
        }
        4 {
            # Array
            return [decodeArray data pos $argument $preserveTags $interpretTags]
        }
        5 {
            # Map
            return [decodeMap data pos $argument $preserveTags $interpretTags]
        }
        6 {
            # Tag
            set tagNum $argument
            set taggedValue [decodeValue data pos $preserveTags $interpretTags]
            
            if {$interpretTags} {
                return [interpretTag $tagNum $taggedValue]
            } elseif {$preserveTags} {
                return [dict create __tag__ $tagNum __value__ $taggedValue]
            } else {
                # Default: just return the value (current behavior)
                return $taggedValue
            }
        }
        7 {
            # Simple value or float
            return [decodeSimple $additionalInfo data pos]
        }
        default {
            error "Unknown major type: $majorType"
        }
    }
}

# Ensure a minimum number of bytes are available for decoding
proc ::cbor::requireBytes {dataVar posVar needed} {
    upvar $dataVar data
    upvar $posVar pos

    set remaining [expr {[string length $data] - $pos}]
    if {$remaining < $needed} {
        error "CBOR_NEED_MORE_DATA $needed $remaining"
    }
}

# Read argument value based on additional info
proc ::cbor::readArgument {dataVar posVar additionalInfo} {
    upvar $dataVar data
    upvar $posVar pos
    
    variable AI_UINT8
    variable AI_UINT16
    variable AI_UINT32
    variable AI_UINT64
    
    if {$additionalInfo < 24} {
        return $additionalInfo
    }
    
    switch -exact -- $additionalInfo {
        24 {
            # 1-byte uint8
            requireBytes data pos 1
            binary scan [string index $data $pos] cu value
            incr pos
            return $value
        }
        25 {
            # 2-byte uint16
            requireBytes data pos 2
            binary scan [string range $data $pos [expr {$pos + 1}]] Su value
            incr pos 2
            return $value
        }
        26 {
            # 4-byte uint32
            requireBytes data pos 4
            binary scan [string range $data $pos [expr {$pos + 3}]] Iu value
            incr pos 4
            return $value
        }
        27 {
            # 8-byte uint64
            requireBytes data pos 8
            binary scan [string range $data $pos [expr {$pos + 7}]] Wu value
            incr pos 8
            return $value
        }
        31 {
            # Indefinite length
            return -1
        }
        default {
            error "Invalid additional info: $additionalInfo"
        }
    }
}

# Read a specified number of bytes
proc ::cbor::readBytes {dataVar posVar length} {
    upvar $dataVar data
    upvar $posVar pos
    
    requireBytes data pos $length
    set bytes [string range $data $pos [expr {$pos + $length - 1}]]
    incr pos $length
    return $bytes
}

# Decode an array
proc ::cbor::decodeArray {dataVar posVar length {preserveTags 0} {interpretTags 0}} {
    upvar $dataVar data
    upvar $posVar pos
    
    set result [list]
    
    if {$length == -1} {
        # Indefinite length - read until break
        while {1} {
            requireBytes data pos 1
            binary scan [string index $data $pos] cu byte
            if {$byte == 0xff} {
                incr pos
                break
            }
            lappend result [decodeValue data pos $preserveTags $interpretTags]
        }
    } else {
        for {set i 0} {$i < $length} {incr i} {
            lappend result [decodeValue data pos $preserveTags $interpretTags]
        }
    }
    
    return $result
}

# Decode a map
proc ::cbor::decodeMap {dataVar posVar length {preserveTags 0} {interpretTags 0}} {
    upvar $dataVar data
    upvar $posVar pos
    
    set result [dict create]
    
    if {$length == -1} {
        # Indefinite length - read until break
        while {1} {
            requireBytes data pos 1
            binary scan [string index $data $pos] cu byte
            if {$byte == 0xff} {
                incr pos
                break
            }
            set key [decodeValue data pos $preserveTags $interpretTags]
            set value [decodeValue data pos $preserveTags $interpretTags]
            dict set result $key $value
        }
    } else {
        for {set i 0} {$i < $length} {incr i} {
            set key [decodeValue data pos $preserveTags $interpretTags]
            set value [decodeValue data pos $preserveTags $interpretTags]
            dict set result $key $value
        }
    }
    
    return $result
}

# Decode simple values and floats
proc ::cbor::decodeSimple {additionalInfo dataVar posVar} {
    upvar $dataVar data
    upvar $posVar pos
    
    variable SIMPLE_FALSE
    variable SIMPLE_TRUE
    variable SIMPLE_NULL
    variable SIMPLE_UNDEFINED
    
    switch -exact -- $additionalInfo {
        20 {
            return false
        }
        21 {
            return true
        }
        22 {
            return null
        }
        23 {
            return undefined
        }
        25 {
            # Half-precision float (16-bit) - convert to double
            binary scan [string range $data $pos [expr {$pos + 1}]] Su bits
            incr pos 2
            return [halfFloatToDouble $bits]
        }
        26 {
            # Single-precision float (32-bit)
            binary scan [string range $data $pos [expr {$pos + 3}]] R floatValue
            incr pos 4
            return $floatValue
        }
        27 {
            # Double-precision float (64-bit)
            binary scan [string range $data $pos [expr {$pos + 7}]] Q floatValue
            incr pos 8
            return $floatValue
        }
        31 {
            # Break stop code
            return "break"
        }
        default {
            # Simple value
            return $additionalInfo
        }
    }
}

# Convert half-precision float to double (simplified)
proc ::cbor::halfFloatToDouble {bits} {
    set sign [expr {($bits >> 15) & 0x1}]
    set exponent [expr {($bits >> 10) & 0x1f}]
    set fraction [expr {$bits & 0x3ff}]
    
    if {$exponent == 0} {
        if {$fraction == 0} {
            return [expr {$sign ? -0.0 : 0.0}]
        }
        # Subnormal
        set value [expr {$fraction / 1024.0 / 16384.0}]
    } elseif {$exponent == 31} {
        if {$fraction == 0} {
            return [expr {$sign ? "-Inf" : "Inf"}]
        }
        return "NaN"
    } else {
        # Normal
        set value [expr {(1.0 + $fraction / 1024.0) * pow(2, $exponent - 15)}]
    }
    
    return [expr {$sign ? -$value : $value}]
}

# Encode with explicit type
proc ::cbor::encodeWithType {value type {canonical 0}} {
    variable SIMPLE_TRUE
    variable SIMPLE_FALSE
    variable SIMPLE_NULL
    
    switch -exact -- $type {
        "integer" { return [encodeInteger $value] }
        "float"   { return [encodeFloat $value] }
        "text"    { return [encodeText $value] }
        "bytes"   { return [encodeBytes $value] }
        "array"   { return [encodeArray $value -canonical $canonical] }
        "map"     { return [encodeMap $value -canonical $canonical] }
        "boolean" { 
            return [encodeSimple [expr {$value ? $SIMPLE_TRUE : $SIMPLE_FALSE}]]
        }
        "null"    { 
            return [encodeSimple $SIMPLE_NULL]
        }
        default {
            error "Unknown type: $type"
        }
    }
}

# Encode a tag
proc ::cbor::encodeTag {tag value} {
    variable MAJOR_TAG
    set result [encodeUnsigned $MAJOR_TAG $tag]
    append result $value
    return $result
}

# Encode a tagged value (alias for convenience)
proc ::cbor::encodeTagged {tag value} {
    set encoded [encode $value]
    return [encodeTag $tag $encoded]
}

# Semantic tag encoding helpers
proc ::cbor::encodeDateTime {dateString} {
    # Tag 0: RFC 3339 datetime string
    return [encodeTagged 0 $dateString]
}

proc ::cbor::encodeEpoch {timestamp} {
    # Tag 1: Epoch-based datetime
    return [encodeTagged 1 $timestamp]
}

proc ::cbor::encodeURI {uri} {
    # Tag 32: URI
    return [encodeTagged 32 $uri]
}

proc ::cbor::encodeSelfDescribe {value} {
    # Tag 55799: Self-describing CBOR
    return [encodeTagged 55799 $value]
}

# Interpret semantic tags
proc ::cbor::interpretTag {tag value} {
    switch -exact -- $tag {
        0 {
            # RFC 3339 datetime string - try to parse it
            if {[catch {clock scan $value -format "%Y-%m-%dT%H:%M:%SZ"}]} {
                # If parsing fails, just return the string
                return $value
            } else {
                return $value
            }
        }
        1 {
            # Epoch timestamp - already in correct format
            return $value
        }
        2 {
            # Positive bignum (byte string) - return as-is for now
            return $value
        }
        3 {
            # Negative bignum - return as-is for now
            return $value
        }
        32 {
            # URI - just return as string
            return $value
        }
        55799 {
            # Self-describe CBOR marker
            return $value
        }
        default {
            # Unknown tag - return with tag info
            return [dict create __tag__ $tag __value__ $value]
        }
    }
}

# Compare bytes for canonical encoding
proc ::cbor::compareBytes {a b} {
    lassign $a aKey aVal
    lassign $b bKey bVal
    
    # First compare by length
    set aLen [string length $aKey]
    set bLen [string length $bKey]
    
    if {$aLen < $bLen} {
        return -1
    } elseif {$aLen > $bLen} {
        return 1
    }
    
    # Same length - lexicographic byte comparison
    return [string compare $aKey $bKey]
}

# Convert CBOR to diagnostic notation
proc ::cbor::toDiagnostic {data} {
    set pos 0
    return [valueToDiagnostic data pos]
}

proc ::cbor::valueToDiagnostic {dataVar posVar} {
    upvar $dataVar data
    upvar $posVar pos
    
    variable MAJOR_UINT
    variable MAJOR_NINT
    variable MAJOR_BYTES
    variable MAJOR_TEXT
    variable MAJOR_ARRAY
    variable MAJOR_MAP
    variable MAJOR_TAG
    variable MAJOR_SIMPLE
    
    binary scan [string index $data $pos] cu initialByte
    incr pos
    
    set majorType [expr {($initialByte >> 5) & 0x07}]
    set additionalInfo [expr {$initialByte & 0x1f}]
    
    if {$majorType != 7} {
        set argument [readArgument data pos $additionalInfo]
    }
    
    switch -exact -- $majorType {
        0 { 
            # Unsigned integer
            return $argument 
        }
        1 { 
            # Negative integer
            return "-[expr {$argument + 1}]" 
        }
        2 { 
            # Byte string
            set bytes [readBytes data pos $argument]
            return "h'[binary encode hex $bytes]'"
        }
        3 {
            # Text string
            set bytes [readBytes data pos $argument]
            set text [encoding convertfrom utf-8 $bytes]
            return "\"[string map {\" \\\"} $text]\""
        }
        4 {
            # Array
            if {$argument == -1} {
                # Indefinite length
                set result "\[_ "
                set first 1
                while {1} {
                    binary scan [string index $data $pos] cu byte
                    if {$byte == 0xff} {
                        incr pos
                        break
                    }
                    if {!$first} { append result ", " }
                    set first 0
                    append result [valueToDiagnostic data pos]
                }
                append result "\]"
            } else {
                set result "\["
                for {set i 0} {$i < $argument} {incr i} {
                    if {$i > 0} { append result ", " }
                    append result [valueToDiagnostic data pos]
                }
                append result "\]"
            }
            return $result
        }
        5 {
            # Map
            if {$argument == -1} {
                # Indefinite length
                set result "{_ "
                set first 1
                while {1} {
                    binary scan [string index $data $pos] cu byte
                    if {$byte == 0xff} {
                        incr pos
                        break
                    }
                    if {!$first} { append result ", " }
                    set first 0
                    append result [valueToDiagnostic data pos]
                    append result ": "
                    append result [valueToDiagnostic data pos]
                }
                append result "}"
            } else {
                set result "{"
                set first 1
                for {set i 0} {$i < $argument} {incr i} {
                    if {!$first} { append result ", " }
                    set first 0
                    append result [valueToDiagnostic data pos]
                    append result ": "
                    append result [valueToDiagnostic data pos]
                }
                append result "}"
            }
            return $result
        }
        6 {
            # Tag
            set taggedVal [valueToDiagnostic data pos]
            return "${argument}(${taggedVal})"
        }
        7 {
            # Simple/float
            switch -exact -- $additionalInfo {
                20 { return "false" }
                21 { return "true" }
                22 { return "null" }
                23 { return "undefined" }
                25 {
                    # Half-precision float
                    binary scan [string range $data $pos [expr {$pos + 1}]] Su bits
                    incr pos 2
                    set floatVal [halfFloatToDouble $bits]
                    return $floatVal
                }
                26 {
                    # Single-precision float
                    binary scan [string range $data $pos [expr {$pos + 3}]] R floatValue
                    incr pos 4
                    return $floatValue
                }
                27 {
                    # Double-precision float
                    binary scan [string range $data $pos [expr {$pos + 7}]] Q floatValue
                    incr pos 8
                    return $floatValue
                }
                31 {
                    return "break"
                }
                default {
                    return "simple($additionalInfo)"
                }
            }
        }
    }
}

# Validate CBOR data
proc ::cbor::validate {data} {
    if {[string length $data] == 0} {
        return 0
    }
    if {[catch {
        set pos 0
        decodeValue data pos
        # Check if we consumed all the data
        if {$pos != [string length $data]} {
            return 0
        }
    } err]} {
        return 0
    }
    return 1
}

# Streaming decode API

proc ::cbor::streamDecoderCreate {channel args} {
    array set opts {-preservetags 0 -interprettags 0 -buffersize 4096}
    array set opts $args

    set decoder [dict create \
        channel $channel \
        buffer "" \
        pos 0 \
        eof 0 \
        preservetags $opts(-preservetags) \
        interprettags $opts(-interprettags) \
        buffersize $opts(-buffersize)]

    return $decoder
}

proc ::cbor::streamDecoderClose {decoderVar} {
    upvar $decoderVar decoder
    # Clear state (channel is managed by caller)
    set decoder [dict create]
}

proc ::cbor::streamHasMore {decoderVar} {
    upvar $decoderVar decoder

    set buffer    [dict get $decoder buffer]
    set pos       [dict get $decoder pos]
    set eof       [dict get $decoder eof]
    set channel   [dict get $decoder channel]
    set buffersize [dict get $decoder buffersize]

    # If there is unread data in the buffer, we definitely have more
    if {$pos < [string length $buffer]} {
        return 1
    }

    # If we've already seen EOF and no buffered data, there is nothing more
    if {$eof} {
        return 0
    }

    # Buffer is exhausted but EOF not known: try to read more
    set chunk [read $channel $buffersize]
    if {[string length $chunk] == 0} {
        set eof 1
        dict set decoder eof $eof
        return 0
    }

    append buffer $chunk
    dict set decoder buffer $buffer
    dict set decoder pos $pos

    return 1
}

proc ::cbor::streamDecodeNext {decoderVar} {
    upvar $decoderVar decoder

    set channel      [dict get $decoder channel]
    set buffersize   [dict get $decoder buffersize]
    set preservetags [dict get $decoder preservetags]
    set interprettags [dict get $decoder interprettags]

    # Local copies for mutation
    set buffer [dict get $decoder buffer]
    set pos    [dict get $decoder pos]
    set eof    [dict get $decoder eof]

    while {1} {
        if {$pos >= [string length $buffer]} {
            if {$eof} {
                error "No more CBOR data in stream"
            }

            # Read more data from channel
            set chunk [read $channel $buffersize]
            if {[string length $chunk] == 0} {
                set eof 1
                # No more data available; fail as incomplete
                error "Incomplete CBOR data at end of stream"
            }
            append buffer $chunk
        }

        # Attempt to decode from current buffer
        set localPos $pos
        if {[catch {
            set value [decodeValue buffer localPos $preservetags $interprettags]
        } err]} {
            if {[string match "CBOR_NEED_MORE_DATA*" $err]} {
                # Need more bytes: read and retry
                if {$eof} {
                    error "Incomplete CBOR data at end of stream"
                }
                set chunk [read $channel $buffersize]
                if {[string length $chunk] == 0} {
                    set eof 1
                    error "Incomplete CBOR data at end of stream"
                }
                append buffer $chunk
                continue
            }
            # Propagate real errors
            error $err
        }

        # Successful decode: update decoder state
        set pos $localPos

        # Optionally trim consumed data to keep buffer small
        if {$pos > 1024} {
            set buffer [string range $buffer $pos end]
            set pos 0
        }

        dict set decoder buffer $buffer
        dict set decoder pos $pos
        dict set decoder eof $eof

        return $value
    }
}

# Streaming encode API

proc ::cbor::streamEncoderCreate {channel} {
    set encoder [dict create \
        channel $channel \
        stack [list]]
    return $encoder
}

proc ::cbor::streamEncoderClose {encoderVar} {
    upvar $encoderVar encoder
    # Verify all containers are closed
    set stack [dict get $encoder stack]
    if {[llength $stack] > 0} {
        error "Unclosed containers in stream encoder"
    }
    set encoder [dict create]
}

proc ::cbor::streamWrite {encoderVar data} {
    upvar $encoderVar encoder
    set channel [dict get $encoder channel]
    puts -nonewline $channel $data
}

proc ::cbor::streamEncodeValue {encoderVar value args} {
    upvar $encoderVar encoder
    set encoded [encode $value {*}$args]
    streamWrite encoder $encoded
}

proc ::cbor::streamEncodeArrayStart {encoderVar args} {
    upvar $encoderVar encoder
    variable MAJOR_ARRAY
    variable AI_INDEFINITE
    
    array set opts {-indefinite 0}
    array set opts $args
    
    if {$opts(-indefinite)} {
        # Indefinite-length array
        set major [expr {$MAJOR_ARRAY << 5}]
        set header [binary format c [expr {$major | $AI_INDEFINITE}]]
        streamWrite encoder $header
        
        # Push to stack
        set stack [dict get $encoder stack]
        lappend stack [dict create type array indefinite 1]
        dict set encoder stack $stack
    } else {
        error "streamEncodeArrayStart requires -indefinite 1 (use streamEncodeValue for definite arrays)"
    }
}

proc ::cbor::streamEncodeMapStart {encoderVar args} {
    upvar $encoderVar encoder
    variable MAJOR_MAP
    variable AI_INDEFINITE
    
    array set opts {-indefinite 0}
    array set opts $args
    
    if {$opts(-indefinite)} {
        # Indefinite-length map
        set major [expr {$MAJOR_MAP << 5}]
        set header [binary format c [expr {$major | $AI_INDEFINITE}]]
        streamWrite encoder $header
        
        # Push to stack
        set stack [dict get $encoder stack]
        lappend stack [dict create type map indefinite 1]
        dict set encoder stack $stack
    } else {
        error "streamEncodeMapStart requires -indefinite 1 (use streamEncodeValue for definite maps)"
    }
}

proc ::cbor::streamEncodeBreak {encoderVar} {
    upvar $encoderVar encoder
    
    # Verify we're in an indefinite container
    set stack [dict get $encoder stack]
    if {[llength $stack] == 0} {
        error "streamEncodeBreak called outside of indefinite container"
    }
    
    set top [lindex $stack end]
    if {![dict get $top indefinite]} {
        error "streamEncodeBreak called in definite-length container"
    }
    
    # Write break marker
    streamWrite encoder [binary format c 0xff]
    
    # Pop from stack
    set stack [lrange $stack 0 end-1]
    dict set encoder stack $stack
}

proc ::cbor::streamEncodeArrayItem {encoderVar value args} {
    upvar $encoderVar encoder
    
    # Verify we're in an array
    set stack [dict get $encoder stack]
    if {[llength $stack] == 0} {
        error "streamEncodeArrayItem called outside of array"
    }
    
    set top [lindex $stack end]
    if {[dict get $top type] ne "array"} {
        error "streamEncodeArrayItem called outside of array"
    }
    
    streamEncodeValue encoder $value {*}$args
}

proc ::cbor::streamEncodeMapPair {encoderVar key value args} {
    upvar $encoderVar encoder
    
    # Verify we're in a map
    set stack [dict get $encoder stack]
    if {[llength $stack] == 0} {
        error "streamEncodeMapPair called outside of map"
    }
    
    set top [lindex $stack end]
    if {[dict get $top type] ne "map"} {
        error "streamEncodeMapPair called outside of map"
    }
    
    # Encode key and value
    streamEncodeValue encoder $key -type text
    streamEncodeValue encoder $value {*}$args
}

# Get size of CBOR data
proc ::cbor::sizeof {data} {
    return [string length $data]
}

# Check if data is self-describing CBOR
proc ::cbor::isSelfDescribing {data} {
    # Check for tag 55799 (0xd9d9f7)
    if {[string length $data] < 3} {
        return 0
    }
    binary scan [string range $data 0 2] H6 prefix
    return [expr {$prefix eq "d9d9f7"}]
}

# Convert CBOR to JSON
proc ::cbor::toJSON {data args} {
    array set opts {-pretty 0 -indent 2}
    array set opts $args
    
    set pos 0
    return [valueToJSON data pos $opts(-pretty) 0 $opts(-indent)]
}

proc ::cbor::valueToJSON {dataVar posVar pretty depth indentSize} {
    upvar $dataVar data
    upvar $posVar pos
    
    variable MAJOR_UINT
    variable MAJOR_NINT
    variable MAJOR_BYTES
    variable MAJOR_TEXT
    variable MAJOR_ARRAY
    variable MAJOR_MAP
    variable MAJOR_TAG
    variable MAJOR_SIMPLE
    
    binary scan [string index $data $pos] cu initialByte
    incr pos
    
    set majorType [expr {($initialByte >> 5) & 0x07}]
    set additionalInfo [expr {$initialByte & 0x1f}]
    
    if {$majorType != 7} {
        set argument [readArgument data pos $additionalInfo]
    }
    
    switch -exact -- $majorType {
        0 { 
            # Unsigned integer
            return $argument 
        }
        1 { 
            # Negative integer
            return [expr {-1 - $argument}]
        }
        2 { 
            # Byte string - encode as base64 string
            set bytes [readBytes data pos $argument]
            return "\"[binary encode base64 -maxlen 0 $bytes]\""
        }
        3 {
            # Text string - escape for JSON
            set bytes [readBytes data pos $argument]
            set text [encoding convertfrom utf-8 $bytes]
            return [jsonEscapeString $text]
        }
        4 {
            # Array
            if {$pretty} {
                set indent [string repeat " " [expr {$depth * $indentSize}]]
                set innerIndent [string repeat " " [expr {($depth + 1) * $indentSize}]]
            }
            
            if {$argument == -1} {
                # Indefinite length
                set items [list]
                while {1} {
                    binary scan [string index $data $pos] cu byte
                    if {$byte == 0xff} {
                        incr pos
                        break
                    }
                    lappend items [valueToJSON data pos $pretty [expr {$depth + 1}] $indentSize]
                }
                if {$pretty && [llength $items] > 0} {
                    return "\[\n${innerIndent}[join $items ",\n${innerIndent}"]\n${indent}\]"
                } else {
                    return "\[[join $items ","]\]"
                }
            } else {
                set items [list]
                for {set i 0} {$i < $argument} {incr i} {
                    lappend items [valueToJSON data pos $pretty [expr {$depth + 1}] $indentSize]
                }
                if {$pretty && [llength $items] > 0} {
                    return "\[\n${innerIndent}[join $items ",\n${innerIndent}"]\n${indent}\]"
                } else {
                    return "\[[join $items ","]\]"
                }
            }
        }
        5 {
            # Map
            if {$pretty} {
                set indent [string repeat " " [expr {$depth * $indentSize}]]
                set innerIndent [string repeat " " [expr {($depth + 1) * $indentSize}]]
            }
            
            if {$argument == -1} {
                # Indefinite length
                set pairs [list]
                while {1} {
                    binary scan [string index $data $pos] cu byte
                    if {$byte == 0xff} {
                        incr pos
                        break
                    }
                    set key [valueToJSON data pos $pretty [expr {$depth + 1}] $indentSize]
                    set value [valueToJSON data pos $pretty [expr {$depth + 1}] $indentSize]
                    if {$pretty} {
                        lappend pairs "${key}: ${value}"
                    } else {
                        lappend pairs "${key}:${value}"
                    }
                }
                if {$pretty && [llength $pairs] > 0} {
                    return "{\n${innerIndent}[join $pairs ",\n${innerIndent}"]\n${indent}}"
                } else {
                    return "{[join $pairs ","]}"
                }
            } else {
                set pairs [list]
                for {set i 0} {$i < $argument} {incr i} {
                    set key [valueToJSON data pos $pretty [expr {$depth + 1}] $indentSize]
                    set value [valueToJSON data pos $pretty [expr {$depth + 1}] $indentSize]
                    if {$pretty} {
                        lappend pairs "${key}: ${value}"
                    } else {
                        lappend pairs "${key}:${value}"
                    }
                }
                if {$pretty && [llength $pairs] > 0} {
                    return "{\n${innerIndent}[join $pairs ",\n${innerIndent}"]\n${indent}}"
                } else {
                    return "{[join $pairs ","]}"
                }
            }
        }
        6 {
            # Tag - skip tag and convert the value
            return [valueToJSON data pos $pretty $depth $indentSize]
        }
        7 {
            # Simple/float
            switch -exact -- $additionalInfo {
                20 { return "false" }
                21 { return "true" }
                22 { return "null" }
                23 { return "null" } ;# undefined -> null in JSON
                25 {
                    # Half-precision float
                    binary scan [string range $data $pos [expr {$pos + 1}]] Su bits
                    incr pos 2
                    set floatVal [halfFloatToDouble $bits]
                    return [formatJSONNumber $floatVal]
                }
                26 {
                    # Single-precision float
                    binary scan [string range $data $pos [expr {$pos + 3}]] R floatValue
                    incr pos 4
                    return [formatJSONNumber $floatValue]
                }
                27 {
                    # Double-precision float
                    binary scan [string range $data $pos [expr {$pos + 7}]] Q floatValue
                    incr pos 8
                    return [formatJSONNumber $floatValue]
                }
                default {
                    # Unknown simple value -> null
                    return "null"
                }
            }
        }
    }
}

# Helper to escape strings for JSON
proc ::cbor::jsonEscapeString {str} {
    set escaped [string map {
        \" \\\"
        \\ \\\\
        \b \\b
        \f \\f
        \n \\n
        \r \\r
        \t \\t
    } $str]
    
    # Escape control characters
    set result ""
    foreach char [split $escaped ""] {
        scan $char %c code
        if {$code < 32} {
            append result [format "\\u%04x" $code]
        } else {
            append result $char
        }
    }
    
    return "\"${result}\""
}

# Helper to format numbers for JSON (handle special float values)
proc ::cbor::formatJSONNumber {num} {
    if {[string is double -strict $num]} {
        if {$num eq "Inf" || $num eq "-Inf"} {
            return "null"  ;# JSON doesn't support infinity
        } elseif {$num eq "NaN"} {
            return "null"  ;# JSON doesn't support NaN
        } else {
            # Format number, removing unnecessary trailing zeros
            set formatted [format "%.15g" $num]
            return $formatted
        }
    }
    return $num
}

# Public API
namespace eval ::cbor {
    namespace export encode decode encodeArray encodeMap encodeBytes encodeText \
        encodeTag encodeTagged encodeDateTime encodeEpoch encodeURI encodeSelfDescribe \
        toDiagnostic toJSON validate sizeof isSelfDescribing
}
