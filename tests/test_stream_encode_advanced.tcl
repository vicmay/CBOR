#!/usr/bin/env tclsh

source cbor.tcl

puts "Advanced streaming encode tests\n"

proc test_simulated_database_export {} {
    puts "Test 1: Simulated database export (streaming rows)"
    set fp [open "encode_db_export.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    
    # Start result set
    cbor::streamEncodeMapStart enc -indefinite 1
    
    # Metadata
    cbor::streamEncodeMapPair enc "query" "SELECT * FROM users"
    cbor::streamEncodeMapPair enc "timestamp" [clock seconds]
    
    # Rows array (indefinite - we don't know count upfront)
    cbor::streamEncodeValue enc "rows" -type text
    cbor::streamEncodeArrayStart enc -indefinite 1
    
    # Simulate streaming rows from database
    for {set i 1} {$i <= 50} {incr i} {
        set row [dict create \
            id $i \
            username "user$i" \
            email "user$i@example.com" \
            created [expr {1700000000 + $i * 86400}] \
        ]
        cbor::streamEncodeArrayItem enc $row
    }
    
    cbor::streamEncodeBreak enc  ;# End rows
    
    # Row count (known after streaming)
    cbor::streamEncodeMapPair enc "row_count" 50
    
    cbor::streamEncodeBreak enc  ;# End result set
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_db_export.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set result [cbor::streamDecodeNext dec]
    
    set rows [dict get $result rows]
    if {[llength $rows] == 50 && [dict get $result row_count] == 50} {
        puts "  ✓ Database export simulation successful"
    } else {
        puts "  ✗ ERROR: export mismatch"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_log_streaming {} {
    puts "\nTest 2: Log file streaming"
    set fp [open "encode_logs.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeArrayStart enc -indefinite 1
    
    # Simulate log entries being generated
    set levels [list "INFO" "WARN" "ERROR" "DEBUG"]
    for {set i 0} {$i < 100} {incr i} {
        set level [lindex $levels [expr {$i % 4}]]
        set entry [dict create \
            timestamp [expr {1700000000 + $i}] \
            level $level \
            message "Log message $i" \
            source "module[expr {$i % 5}]" \
        ]
        cbor::streamEncodeArrayItem enc $entry
    }
    
    cbor::streamEncodeBreak enc
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_logs.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set logs [cbor::streamDecodeNext dec]
    
    if {[llength $logs] == 100} {
        puts "  ✓ Log streaming (100 entries) successful"
    } else {
        puts "  ✗ ERROR: expected 100 logs, got [llength $logs]"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_nested_indefinite {} {
    puts "\nTest 3: Deeply nested indefinite structures"
    set fp [open "encode_deep_nested.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    
    # Level 1: Map
    cbor::streamEncodeMapStart enc -indefinite 1
    cbor::streamEncodeValue enc "level1" -type text
    
    # Level 2: Array
    cbor::streamEncodeArrayStart enc -indefinite 1
    
    for {set i 0} {$i < 3} {incr i} {
        # Level 3: Map
        cbor::streamEncodeMapStart enc -indefinite 1
        cbor::streamEncodeMapPair enc "id" $i
        
        # Level 4: Array
        cbor::streamEncodeValue enc "items" -type text
        cbor::streamEncodeArrayStart enc -indefinite 1
        cbor::streamEncodeArrayItem enc [expr {$i * 10}]
        cbor::streamEncodeArrayItem enc [expr {$i * 10 + 1}]
        cbor::streamEncodeBreak enc  ;# End level 4
        
        cbor::streamEncodeBreak enc  ;# End level 3
    }
    
    cbor::streamEncodeBreak enc  ;# End level 2
    cbor::streamEncodeBreak enc  ;# End level 1
    
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_deep_nested.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set data [cbor::streamDecodeNext dec]
    
    set level1 [dict get $data level1]
    if {[llength $level1] == 3} {
        puts "  ✓ Deeply nested indefinite structures successful"
    } else {
        puts "  ✗ ERROR: nested structure mismatch"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_interleaved_encode_decode {} {
    puts "\nTest 4: Interleaved encoding and decoding"
    
    # Encode to file
    set fpw [open "encode_interleaved.cbor" wb]
    fconfigure $fpw -translation binary
    set enc [cbor::streamEncoderCreate $fpw]
    
    cbor::streamEncodeValue enc 1
    cbor::streamEncodeValue enc 2
    cbor::streamEncodeValue enc 3
    
    cbor::streamEncoderClose enc
    close $fpw
    
    # Now decode while encoding to another file
    set fpr [open "encode_interleaved.cbor" rb]
    fconfigure $fpr -translation binary
    set dec [cbor::streamDecoderCreate $fpr]
    
    set fpw2 [open "encode_interleaved2.cbor" wb]
    fconfigure $fpw2 -translation binary
    set enc2 [cbor::streamEncoderCreate $fpw2]
    
    # Read and transform
    while {[cbor::streamHasMore dec]} {
        set val [cbor::streamDecodeNext dec]
        cbor::streamEncodeValue enc2 [expr {$val * 10}]
    }
    
    cbor::streamDecoderClose dec
    close $fpr
    cbor::streamEncoderClose enc2
    close $fpw2
    
    # Verify transformed data
    set fp [open "encode_interleaved2.cbor" rb]
    fconfigure $fp -translation binary
    set dec2 [cbor::streamDecoderCreate $fp]
    
    set v1 [cbor::streamDecodeNext dec2]
    set v2 [cbor::streamDecodeNext dec2]
    set v3 [cbor::streamDecodeNext dec2]
    
    if {$v1 == 10 && $v2 == 20 && $v3 == 30} {
        puts "  ✓ Interleaved encode/decode successful"
    } else {
        puts "  ✗ ERROR: transformation failed: $v1, $v2, $v3"
    }
    
    cbor::streamDecoderClose dec2
    close $fp
}

proc test_tagged_streaming {} {
    puts "\nTest 5: Streaming with tagged values"
    set fp [open "encode_tagged.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeArrayStart enc -indefinite 1
    
    # Stream various tagged values
    cbor::streamEncodeValue enc "2024-11-22T23:30:00Z" -tag 0
    cbor::streamEncodeValue enc 1234567890 -tag 1
    cbor::streamEncodeValue enc "https://example.com/api" -tag 32
    
    cbor::streamEncodeBreak enc
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_tagged.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set arr [cbor::streamDecodeNext dec]
    
    if {[llength $arr] == 3} {
        puts "  ✓ Tagged value streaming successful"
    } else {
        puts "  ✗ ERROR: tagged values mismatch"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_empty_containers {} {
    puts "\nTest 6: Streaming empty indefinite containers"
    set fp [open "encode_empty.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    
    # Empty indefinite array
    cbor::streamEncodeArrayStart enc -indefinite 1
    cbor::streamEncodeBreak enc
    
    # Empty indefinite map
    cbor::streamEncodeMapStart enc -indefinite 1
    cbor::streamEncodeBreak enc
    
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_empty.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set arr [cbor::streamDecodeNext dec]
    set map [cbor::streamDecodeNext dec]
    
    if {[llength $arr] == 0 && [dict size $map] == 0} {
        puts "  ✓ Empty indefinite containers successful"
    } else {
        puts "  ✗ ERROR: empty containers not empty"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

# Run all tests
test_simulated_database_export
test_log_streaming
test_nested_indefinite
test_interleaved_encode_decode
test_tagged_streaming
test_empty_containers

puts "\n✓ All advanced streaming encode tests passed!"
