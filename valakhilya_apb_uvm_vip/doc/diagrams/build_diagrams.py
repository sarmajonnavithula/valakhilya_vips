import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from diagram_lib import *

P = "valakhilya_apb_uvm_vip_"
import os

# ---------- 1. architecture ----------
d=Dia("valakhilya_apb_uvm_vip - top level architecture",1200,880)

d.label(600,72,"one environment, one interface, any number of masters and slaves",12,"middle",False,"#64748b")
d.box("test",40,92,420,54,"uvm_test + virtual sequences|"+P+"virtual_sequencer","dut")
d.box("env",40,190,1120,470,"", "container")
d.label(64,218,P+"environment",13,"start",True,"#1f2733")
d.edge("test","env","uvm_config_db",True)
d.box("ma",70,240,320,390,"", "agent"); d.label(94,268,"master agent (x N)",12,"start",True,"#1f2733")
d.box("mseq",90,286,130,52,"master_sequencer")
d.box("mdrv",236,286,130,52,"master_driver")
d.box("mmon",90,354,130,52,"master_monitor")
d.box("mcfg",236,354,130,52,"master_configuration","config")
d.box("mcov",90,422,276,44,"master_coverage","check")
d.box("mif",90,486,276,44,"master_clocking_block","iface")
d.box("sa",420,240,320,390,"", "agent"); d.label(444,268,"slave agent (x M)",12,"start",True,"#1f2733")
d.box("sdrv",440,286,130,52,"slave_driver")
d.box("smon",586,286,130,52,"slave_monitor")
d.box("sseq",440,354,130,52,"slave_sequencer","config")
d.box("scfg",586,354,130,52,"slave_configuration","config")
d.box("scov",440,422,276,44,"slave_coverage","check")
d.box("sif",440,486,276,44,"slave_clocking_block","iface")
d.box("sb",770,240,360,226,"","check")
d.label(950,270,P+"scoreboard",11.5,"middle",True,"#1f2733")
d.box("mem",790,282,320,44,"expected memory (associative array)","check")
d.box("ral",790,340,320,44,"register model mirror","reg")
d.box("cmp",790,398,320,50,"compare memory, mirror and bus","check")
d.box("cc",770,486,360,44,"coverage_report","check")
d.box("ecfg",70,676,360,54,"environment_configuration","config")
d.box("ralb",770,676,360,54,"register_adapter + register_block_base","reg")
d.box("ifc",380,776,440,64,"valakhilya_apb_uvm_vip_interface|master, slave and monitor clocking blocks","iface")
d.box("dut",950,776,220,64,"DUT or example design","dut")
d.edge("mseq","mdrv","transfer / response"); d.edge("sdrv","sseq","response",True)
d.edge("ma","ifc"); d.edge("sa","ifc"); d.edge("ifc","dut","APB3 / APB4 pins",True)
d.edge("mmon","sb","",True); d.edge("smon","sb","",True)
save(d,"vip_architecture")

# ---------- 2. class hierarchy ----------
lanes=[("uvm_object",["environment_configuration","master_configuration","slave_configuration"],"config"),
 ("uvm_sequence_item",["master_transaction","slave_transaction"],""),
 ("uvm_sequence #(item)",["base_sequence","read_sequence","write_sequence"],""),
 ("uvm_sequence #(item)",["read_write_sequence","slave_error_sequence","virtual_sequence_base"],""),
 ("uvm_sequencer #(item)",["master_sequencer","slave_sequencer","virtual_sequencer"],""),
 ("uvm_driver #(item)",["master_driver","slave_driver"],""),
 ("uvm_monitor",["master_monitor","slave_monitor"],""),
 ("uvm_agent",["master_agent","slave_agent"],"agent"),
 ("uvm_env",["environment"],"agent"),
 ("uvm_scoreboard",["scoreboard"],"check"),
 ("uvm_subscriber #(item)",["master_coverage","slave_coverage","coverage"],"check"),
 ("uvm_subscriber / uvm_object",["coverage_report"],"check"),
 ("uvm_reg_adapter",["register_adapter"],"reg"),
 ("uvm_reg_block",["register_block_base"],"reg")]
COLW=1000; CH=58
d=Dia("valakhilya_apb_uvm_vip - class hierarchy",2060,1360)
d.label(1030,72,"every VIP class carries the valakhilya_apb_uvm_vip_ prefix; grey boxes are the UVM base classes",12,"middle",False,"#64748b")
for ci in range(2):
    y=100
    for li,(parent,kids,kind) in enumerate(lanes):
        if li//7!=ci: continue
        gx=40+ci*COLW
        h=kids[0] and (len(kids)*CH-8)
        pend=y+h
        d.box(f"p{ci}_{li}",gx,y,300,50,parent,"dut")
        yy=y
        for j,kid in enumerate(kids):
            d.box(f"k{ci}_{li}_{j}",gx+330,yy,600,50,P+kid,kind or "comp")
            d.edge(f"p{ci}_{li}",f"k{ci}_{li}_{j}")
            yy+=CH
        y=pend+30
d.label(40,1300,"Not classes: valakhilya_apb_uvm_vip_package (compilation unit), valakhilya_apb_uvm_vip_defines (macros),",11,"start",False,"#64748b")
d.label(40,1322,"valakhilya_apb_uvm_vip_interface (SystemVerilog interface with master, slave and monitor clocking blocks).",11,"start",False,"#64748b")
save(d,"class_hierarchy")

# ---------- 3. master agent ----------
d=Dia("valakhilya_apb_uvm_vip - master agent",1120,660)
d.label(560,72,"inside valakhilya_apb_uvm_vip_master_agent",12,"middle",False,"#64748b")
d.box("mcfg",40,96,320,70,"master_configuration","config")
d.box("mseq",40,206,430,60,"master_sequencer","config")
d.box("mdrv",40,306,430,250,"","comp")
d.label(64,334,P+"master_driver",12,"start",True,"#1f2733")
d.box("t1",64,352,382,40,"build_phase: get configuration, create ports","comp")
d.box("t2",64,402,382,40,"run_phase: apply_reset, then get_next_item","comp")
d.box("t3",64,452,382,40,"drive_setup: psel, paddr, pwrite, pstrb, pprot","comp")
d.box("t4",64,502,382,40,"drive_access: penable, wait pready, sample prdata","comp")
d.box("mmon",540,206,320,190,"","comp")
d.label(564,234,P+"master_monitor",12,"start",True,"#1f2733")
d.box("s1",564,252,272,40,"samples pins in monitor_cb","comp")
d.box("s2",564,302,272,40,"builds master_transaction","comp")
d.box("s3",564,352,272,40,"writes master_analysis_port","comp")
d.box("mcov",900,206,190,110,"master_coverage","check")
d.box("mck",540,440,320,60,"master_clocking_block","iface")
d.edge("mcfg","mseq","configures",True); d.edge("mseq","mdrv","transfer")
d.edge("mdrv","mmon","pins",True); d.edge("mmon","mcov","analysis port")
d.edge("mdrv","mck","drives",True)
save(d,"master_agent_detail")

# ---------- 4. slave agent ----------
d=Dia("valakhilya_apb_uvm_vip - slave agent",1120,720)
d.label(560,72,"inside valakhilya_apb_uvm_vip_slave_agent",12,"middle",False,"#64748b")
d.box("scfg",40,96,340,64,"slave_configuration","config")
d.box("sdrv",40,200,430,320,"","comp")
d.label(64,228,P+"slave_driver",12,"start",True,"#1f2733")
d.box("a1",64,246,382,40,"build_phase: get configuration, create memory","comp")
d.box("a2",64,296,382,40,"autonomous mode: answer every transfer","comp")
d.box("a3",64,346,382,40,"reactive mode: wait for slave_response_sequence","comp")
d.box("a4",64,396,382,40,"pready delay from configuration or item","comp")
d.box("a5",64,446,382,40,"pslverr only when the item asks for it","comp")
d.box("smon",540,200,320,190,"","comp")
d.label(564,228,P+"slave_monitor",12,"start",True,"#1f2733")
d.box("b1",564,246,272,40,"samples pins in slave_cb","comp")
d.box("b2",564,296,272,40,"builds slave_transaction","comp")
d.box("b3",564,346,272,40,"writes slave_analysis_port","comp")
d.box("scov",900,200,190,110,"slave_coverage","check")
d.box("sseq",540,440,320,60,"slave_sequencer","config")
d.box("sck",540,540,320,60,"slave_clocking_block","iface")
d.edge("scfg","sdrv","configures",True); d.edge("sseq","sdrv","item",True)
d.edge("sdrv","smon","pins",True); d.edge("smon","scov","analysis port")
d.edge("sdrv","sck","drives",True)
save(d,"slave_agent_detail")

# ---------- 5. scoreboard flow ----------
d=Dia("valakhilya_apb_uvm_vip_scoreboard - checking flow",1140,900)
d.straight=True
d.label(570,72,"one path per transfer, from a monitor to the verdict of the test",12,"middle",False,"#64748b")
d.box("in",390,96,380,50,"transfer from the master analysis port or the slave analysis port","dut")
d.box("reset",390,186,380,50,"reset event seen?","decision")
d.box("clr",810,178,300,66,"clear memory and counters|seed register space from RAL","check")
d.box("wr",390,278,380,50,"direction write?","decision")
d.box("strobe",60,360,420,64,"apply write strobes to expected_memory","check")
d.box("rd",660,352,420,80,"compare known bytes with expected_memory|an unknown word is an uninitialised read","check")
d.box("ral",390,462,380,50,"register model present?","decision")
d.box("mir",660,552,420,72,"compare the mirror, maintained by|the register predictor, with the bus","reg")
d.box("verdict",390,660,380,64,"count pass or fail, name every mismatch","decision")
d.box("cov",820,760,300,50,"coverage_report","check")
d.edge("in","reset")
d.edge("reset","clr","yes",True)
d.edge("reset","wr","no")
d.edge("wr","strobe","write")
d.edge("wr","rd","read")
d.edge("strobe","ral","")
d.edge("rd","ral","")
d.edge("ral","mir","yes")
d.edge("ral","verdict","no")
d.edge("mir","verdict","")
d.edge("verdict","cov","",True)
save(d,"scoreboard_flow")

# ---------- 6. RAL integration ----------
d=Dia("valakhilya_apb_uvm_vip - register abstraction layer integration",1120,660)
d.label(560,72,"how a sequence, the adapter and the bus meet",12,"middle",False,"#64748b")
d.box("seq",40,110,300,66,"register sequence|uvm_reg write() / read()","dut")
d.box("map",40,220,300,66,"uvm_reg_map","reg")
d.box("adp",400,220,300,120,"","reg")
d.label(424,246,P+"register_adapter",12,"start",True,"#1f2733")
d.box("a1",424,262,196,38,"reg2bus: reg item to transfer","comp")
d.box("a2",424,306,196,38,"bus2reg: transfer to reg item","comp")
d.box("mseq",760,220,300,60,"master_sequencer","config")
d.box("mdrv",760,320,300,60,"master_driver","comp")
d.box("blk",40,420,320,150,"","reg")
d.label(64,446,P+"register_block_base",12,"start",True,"#1f2733")
d.box("b1",64,470,272,38,"mirror of every register","comp")
d.box("b2",64,520,272,38,"reset, predict, compare","comp")
d.box("sb",420,420,340,150,"","check")
d.label(444,446,P+"scoreboard",12,"start",True,"#1f2733")
d.box("s1",444,466,292,38,"mirror compared with the bus","check")
d.box("ifc",760,420,300,60,"valakhilya_apb_uvm_vip_interface","iface")
d.edge("seq","map"); d.edge("map","adp","reg2bus"); d.edge("adp","mseq","transfer"); d.edge("mseq","mdrv")
d.edge("mdrv","ifc"); d.edge("sb","blk","predict",True); d.edge("ifc","sb","monitor",True)
save(d,"ral_integration")
print("all diagrams written")
