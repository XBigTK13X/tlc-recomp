import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.mem.Memory;
import ghidra.program.model.mem.MemoryBlock;

public class GhidraBorlandRecover extends GhidraScript {

    private static final byte[] PROLOGUE = {(byte) 0x55, (byte) 0x8B, (byte) 0xEC};

    @Override
    public void run() throws Exception {
        fillGaps();
        analyzeChanges(currentProgram);
    }

    private boolean startsWithPrologue(Memory memory, Address address) throws Exception {
        for (int ii = 0; ii < PROLOGUE.length; ii++) {
            if (memory.getByte(address.add(ii)) != PROLOGUE[ii]) {
                return false;
            }
        }
        return true;
    }

    private void fillGaps() throws Exception {
        Memory memory = currentProgram.getMemory();
        int createdCount = 0;
        for (MemoryBlock block : memory.getBlocks()) {
            if (!block.isExecute() || !block.isInitialized()) {
                continue;
            }
            long length = block.getSize() - PROLOGUE.length;
            for (long offset = 0; offset <= length && !monitor.isCancelled(); offset++) {
                Address address = block.getStart().add(offset);
                if (getFunctionContaining(address) != null || !startsWithPrologue(memory, address)) {
                    continue;
                }
                if (getInstructionAt(address) == null) {
                    clearListing(address, address.add(PROLOGUE.length - 1));
                    disassemble(address);
                }
                if (getInstructionAt(address) != null && createFunction(address, null) != null) {
                    createdCount++;
                }
            }
        }
        println("Gap fill: created " + createdCount + " functions");
    }
}
