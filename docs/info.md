<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works


The system processes a 16-bit radicand and generates an 8-bit square root. The algorithm processes two bits of the radicand during each iteration, starting with the most significant bits (MSBs), and generates one bit of the square root per computation cycle.

This architecture avoids the use of multipliers and dividers by employing registers, shift operations, combinational logic, and a single adder-subtractor reused throughout the iterative process.
It is based on: 
Yamin Li and Wanming Chu, "A new non-restoring square root algorithm and its VLSI implementations," *Proceedings International Conference on Computer Design. VLSI in Computers and Processors*, Austin, TX, USA, 1996, pp. 538-544, doi: [10.1109/ICCD.1996.563604](https://doi.org/10.1109/ICCD.1996.563604).


The digital architecture is divided into a control unit and a datapath. The control unit generates the signals required to coordinate the different stages of the square root computation, while the datapath executes the arithmetic and data storage operations.

```mermaid
flowchart TD
    START["start_i"] --> TRIGGER["sqrt_trigger"]
    INPUT["radicand_i [15:0]"] --> RAD
    subgraph SQRT["SQRT"]
        TRIGGER --> FSM
        subgraph CTRL["SQRT_Control"]
            FSM["SQRT_State_Machine<br/>Moore FSM"] --> COUNTER["SQRT_Counter"]
            COUNTER --> FSM
        end
        subgraph DP["Datapath"]
            RAD["Radicand Register<br/>PI/SO — Two 8-bit registers"] -->|"2 bits"| ADD["Adder_Sub<br/>18 bits"]
            ADD --> REM["Remainder Register<br/>18 bits"]
            ADD -->|"Result sign / new root bit"| ROOT["Partial Square Root Register<br/>SI/PO — 16 bits"]
            REM --> ADD
            ROOT --> ADD
            ROOT -->|"8 bits"| OUTREG["Output Register<br/>8 bits"]
        end
        FSM -.-> RAD
        FSM -.-> REM
        FSM -.-> ROOT
        FSM -.-> OUTREG
    end
    FSM --> READY["ready_o"]
    OUTREG --> OUTPUT["square_root_o [7:0]"]
    classDef datapath fill:#e8f1ff,stroke:#2563eb,color:#172554
    classDef control fill:#f1f5f9,stroke:#64748b,color:#1e293b
    class RAD,ADD,REM,ROOT,OUTREG datapath
    class TRIGGER,FSM,COUNTER control
```

## How to test

Set a 16-bit value in the radicand[14:0] and then pressed start; the result is presented at square_root[7:0]

## External hardware

There is no need for extra hardware 
