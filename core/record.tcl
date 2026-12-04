# What this shows: one record format for each source, its checks, and its JSON form.
# APIs: ztcl::json (encode by a schema, parse), and Tcl core: dict, lsearch, regexp.
#   No Tk, no clock, no file, no random.
# Platforms: each. A caller gives the record or the text of one JSON line.
# SPDX-License-Identifier: MIT

# The record of Dark Alley (docs/dev/spec.md, section 3.2).
#
# Each source gives the same record: a dict with the keys below. A field
# that a source cannot read is absent, and `missing` gives the reason in
# one line. A counter stays raw and grows, and core/rates.tcl turns two
# records into rates.
#
#   t        the time of the sample, in ms since the start of the source
#   os       linux, macos, or windows
#   host     {name kernel cores model user}; user is the user of the app
#   uptime   seconds since the boot of the host
#   cpu      {total COUNTERS cores {COUNTERS ...} kinds {p {0 1} e {2 3}}
#             freq {MHz ...} load {1m 5m 15m}}
#   mem      {total used avail cached swap_total swap_used compressed}
#   procs    {cols {pid ppid name user state cpu_ns rss vsz threads nice
#             start ...} rows {{...} ...}}
#   disks    {NAME {read_b write_b read_ops write_ops busy_ns} ...}
#   fs       {MOUNT {size free type dev} ...}
#   net      {IFACE {rx_b tx_b rx_pk tx_pk} ...}
#   gpus     {ID {name vendor busy_pct mem_used mem_total temp_mc power_mw
#             engines {ENGINE busy_pct ...} procs {PID {busy_ns mem ?engine?} ...}} ...}
#   sensors  {NAME {kind temp|fan|power value unit} ...}
#   power    {battery {pct state power_mw} energy {NAME {uj max_uj} ...}}
#   os_extra {linux {...}} or {macos {...}} or {windows {...}}
#   missing  {FIELD REASON ...}
#
# COUNTERS is a dict of CPU time in ns: user, system, idle, iowait, and
# other (irq, softirq, steal, and nice time that is not user time).
#
# A process has the key {pid start}: `start` is the start time of the
# process in ns since the boot, so a reused PID gives a new key.

package require ztcl::json

namespace eval da::record {
    # The top fields, in order, with the unit and the line of the docs.
    variable fields {
        t        {unit ms     doc "the time of the sample since the start of the source"}
        os       {unit name   doc "linux, macos, or windows"}
        host     {unit text   doc "the name, the kernel, the count of cores, the model, and the user of the app"}
        uptime   {unit s      doc "seconds since the boot"}
        cpu      {unit ns     doc "CPU time counters, the total and each core; freq in MHz"}
        mem      {unit bytes  doc "memory and swap"}
        procs    {unit table  doc "one row for each process; cpu_ns in ns, rss and vsz in bytes"}
        disks    {unit bytes  doc "bytes and operations of each disk; busy_ns in ns"}
        fs       {unit bytes  doc "the size and the free space of each mount"}
        net      {unit bytes  doc "bytes and packets of each interface"}
        gpus     {unit mixed  doc "busy in %, memory in bytes, temperature in mC, power in mW"}
        sensors  {unit mixed  doc "a temperature in mC, a fan in rpm, a power in mW"}
        power    {unit uJ     doc "the battery, and energy counters in uJ"}
        os_extra {unit mixed  doc "the numbers that only one OS has"}
        missing  {unit text   doc "the reason of each field that the source cannot read"}
    }

    # The columns of a procs table that hold text. Each other column holds
    # a number.
    variable text_cols {name user state cgroup cmd unit container}

    # The columns that each procs table has. A source can add columns
    # after these, such as cgroup, cmd, energy_nj, or handles.
    variable proc_cols {pid ppid name user state cpu_ns rss vsz threads nice start}

    # The keys of the CPU counters.
    variable cpu_keys {user system idle iowait other}

    # The JSON schema of a record. A kind is one of:
    #   s            a scalar: a JSON number when it reads as one, else a string
    #   t            text: always a JSON string
    #   procs        the procs table: the text columns are strings
    #   d            an object of scalars
    #   {d K}        an object whose values have kind K
    #   l            an array of scalars
    #   {l K}        an array whose items have kind K
    #   {o {KEY K}}  an object with these keys; a key not listed is a scalar
    variable schema {o {
        os t
        host {o {name t kernel t model t user t}}
        cpu {o {total d cores {l d} kinds {d l} freq l load l}}
        mem d
        procs procs
        disks {d d}
        fs {d {o {type t dev t}}}
        net {d d}
        gpus {d {o {name t vendor t engines d procs {d {o {engine t}}}}}}
        sensors {d {o {kind t unit t label t}}}
        power {o {battery {o {state t}} energy {d d}}}
        os_extra {o {
            linux {o {psi {d d} cgroups {d {o {unit t container t}}} units {d {o {state t}}}}}
            macos {o {thermal t}}
            windows {o {services {d {o {state t start t display t}}}}}
        }}
        missing {d t}
    }}

    # The JSON schema of the rates of core/rates.tcl.
    variable rates_schema {o {
        cpu {o {cores l}}
        procs {d d}
        new l
        gone l
        disks {d d}
        net {d d}
        energy d
        gpus {d {o {procs d}}}
        cgroups {d d}
        units {d d}
    }}

    namespace export fields proc_cols cpu_keys col proc_key check \
        to_json from_json schema rates_schema encode
}

# da::record::fields
#
# Returns the top fields as a dict: FIELD {unit UNIT doc TEXT}.
proc da::record::fields {} {
    variable fields
    return $fields
}

# da::record::proc_cols
#
# Returns the columns that each procs table has, in order.
proc da::record::proc_cols {} {
    variable proc_cols
    return $proc_cols
}

# da::record::cpu_keys
#
# Returns the keys of a dict of CPU counters.
proc da::record::cpu_keys {} {
    variable cpu_keys
    return $cpu_keys
}

# da::record::schema
#
# Returns the JSON schema of a record.
proc da::record::schema {} {
    variable schema
    return $schema
}

# da::record::col cols name
#
# Returns the index of a column of a procs table, or -1.
proc da::record::col {cols name} {
    return [lsearch -exact $cols $name]
}

# da::record::proc_key pid start
#
# Returns the key of a process: the PID and the start time.
proc da::record::proc_key {pid start} {
    return "$pid:$start"
}

# da::record::check record
#
# Returns a list of the problems of a record, or an empty list for a good
# record. A problem is one line of text that names the field.
proc da::record::check {record} {
    variable fields
    variable proc_cols
    variable cpu_keys
    set problems {}
    if {[catch {dict size $record}]} {
        return [list "record: not a dict"]
    }
    foreach key [dict keys $record] {
        if {![dict exists $fields $key]} {
            lappend problems "$key: not a field of the record"
        }
    }
    foreach key {t os} {
        if {![dict exists $record $key]} {
            lappend problems "$key: missing"
        }
    }
    if {[dict exists $record t] && ![string is entier -strict [dict get $record t]]} {
        lappend problems "t: not an integer of ms"
    }
    if {[dict exists $record os] && [dict get $record os] ni {linux macos windows}} {
        lappend problems "os: not linux, macos, or windows"
    }
    if {[dict exists $record cpu total]} {
        foreach k $cpu_keys {
            if {![dict exists $record cpu total $k]} {
                lappend problems "cpu.total.$k: missing"
            } elseif {![IsCount [dict get $record cpu total $k]]} {
                lappend problems "cpu.total.$k: not a count of ns"
            }
        }
    }
    if {[dict exists $record mem]} {
        dict for {k v} [dict get $record mem] {
            if {![IsCount $v]} { lappend problems "mem.$k: not a count of bytes" }
        }
    }
    if {[dict exists $record procs]} {
        set cols [dict get $record procs cols]
        foreach c $proc_cols {
            if {$c ni $cols} { lappend problems "procs.cols: no column $c" }
        }
        set n [llength $cols]
        set i 0
        foreach row [dict get $record procs rows] {
            if {[llength $row] != $n} {
                lappend problems "procs.rows.$i: [llength $row] values for $n columns"
            }
            incr i
        }
    }
    foreach {field keys} {
        disks {read_b write_b read_ops write_ops}
        net {rx_b tx_b rx_pk tx_pk}
        fs {size free}
    } {
        if {![dict exists $record $field]} continue
        dict for {name v} [dict get $record $field] {
            foreach k $keys {
                if {[dict exists $v $k] && ![IsCount [dict get $v $k]]} {
                    lappend problems "$field.$name.$k: not a count"
                }
            }
        }
    }
    if {[dict exists $record sensors]} {
        dict for {name v} [dict get $record sensors] {
            if {![dict exists $v kind] || [dict get $v kind] ni {temp fan power}} {
                lappend problems "sensors.$name.kind: not temp, fan, or power"
            }
        }
    }
    if {[dict exists $record missing]} {
        dict for {k reason} [dict get $record missing] {
            if {[string first "\n" $reason] >= 0 || $reason eq ""} {
                lappend problems "missing.$k: the reason is not one line"
            }
        }
    }
    return $problems
}

# True for an integer that is zero or more.
proc da::record::IsCount {v} {
    expr {[string is entier -strict $v] && $v >= 0}
}

# da::record::rates_schema
#
# Returns the JSON schema of the rates.
proc da::record::rates_schema {} {
    variable rates_schema
    return $rates_schema
}

# da::record::encode schema value
#
# Returns a value as JSON by a schema of the kinds above.
proc da::record::encode {schema value} {
    return [Encode $schema $value]
}

# da::record::to_json record
#
# Returns the record as one line of JSON.
proc da::record::to_json {record} {
    variable schema
    return [Encode $schema $record]
}

# da::record::from_json text
#
# Returns the record of one line of JSON. A JSON object gives a dict and
# an array gives a list.
proc da::record::from_json {text} {
    return [ztcl::json::parse -null {} $text]
}

# Encodes a value by its kind of the schema.
proc da::record::Encode {kind value} {
    switch -- [lindex $kind 0] {
        s - "" {
            return [Scalar $value]
        }
        t {
            return [ztcl::json::string $value]
        }
        procs {
            return [EncodeProcs $value]
        }
        d {
            set inner [expr {[llength $kind] > 1 ? [lindex $kind 1] : "s"}]
            set members {}
            dict for {k v} $value {
                lappend members $k [Encode $inner $v]
            }
            return [ztcl::json::object {*}$members]
        }
        l {
            set inner [expr {[llength $kind] > 1 ? [lindex $kind 1] : "s"}]
            set items {}
            foreach v $value {
                lappend items [Encode $inner $v]
            }
            return [ztcl::json::array {*}$items]
        }
        o {
            set keys [lindex $kind 1]
            set members {}
            dict for {k v} $value {
                set inner [expr {[dict exists $keys $k] ? [dict get $keys $k] : "s"}]
                lappend members $k [Encode $inner $v]
            }
            return [ztcl::json::object {*}$members]
        }
    }
    error "da::record: bad kind \"$kind\""
}

# Encodes a procs table: the text columns are strings, and each other
# column is a number or, when empty, a string.
proc da::record::EncodeProcs {procs} {
    variable text_cols
    set cols [dict get $procs cols]
    set kinds {}
    foreach c $cols {
        lappend kinds [expr {$c in $text_cols}]
    }
    set rows {}
    foreach row [dict get $procs rows] {
        set items {}
        foreach v $row text $kinds {
            lappend items [expr {$text ? [ztcl::json::string $v] : [Scalar $v]}]
        }
        lappend rows [ztcl::json::array {*}$items]
    }
    set colj {}
    foreach c $cols {
        lappend colj [ztcl::json::string $c]
    }
    return [ztcl::json::object cols [ztcl::json::array {*}$colj] \
        rows [ztcl::json::array {*}$rows]]
}

# A JSON number when the text reads as one, else a JSON string.
proc da::record::Scalar {value} {
    if {[regexp {^-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)?$} $value]} {
        return [ztcl::json::number $value]
    }
    return [ztcl::json::string $value]
}
