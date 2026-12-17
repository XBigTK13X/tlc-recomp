import java.util.HashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.nio.charset.StandardCharsets;

import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.mem.Memory;
import ghidra.program.model.mem.MemoryBlock;
import ghidra.program.model.symbol.Namespace;
import ghidra.program.model.symbol.SourceType;
import ghidra.program.model.symbol.SymbolTable;

public class GhidraMsvcRecover extends GhidraScript {

    private static final int ALIGNMENT = 16;
    private static final int DESCRIPTOR_NAME_OFFSET = 8;
    private static final int LOCATOR_DESCRIPTOR_OFFSET = 12;

    @Override
    public void run() throws Exception {
        fillGaps();
        labelVirtualTables();
        analyzeChanges(currentProgram);
    }

    private void fillGaps() throws Exception {
        Memory memory = currentProgram.getMemory();
        int createdCount = 0;
        for (MemoryBlock block : memory.getBlocks()) {
            if (!block.isExecute() || !block.isInitialized()) {
                continue;
            }
            long blockStart = block.getStart().getOffset();
            long blockEnd = block.getEnd().getOffset();
            long offset = (blockStart + ALIGNMENT - 1) / ALIGNMENT * ALIGNMENT;
            for (; offset <= blockEnd && !monitor.isCancelled(); offset += ALIGNMENT) {
                Address address = block.getStart().add(offset - blockStart);
                if (getFunctionContaining(address) != null) {
                    continue;
                }
                int firstByte = memory.getByte(address) & 0xFF;
                if (firstByte == 0x00 || firstByte == 0x90 || firstByte == 0xCC) {
                    continue;
                }
                if (getInstructionAt(address) == null) {
                    boolean insideData = getDataContaining(address) != null && getDataContaining(address).isDefined();
                    if (getInstructionContaining(address) != null || insideData) {
                        continue;
                    }
                    disassemble(address);
                }
                if (getInstructionAt(address) != null && createFunction(address, null) != null) {
                    createdCount++;
                }
            }
        }
        println("Gap fill: created " + createdCount + " functions");
    }

    private Map<Long, String> findTypeDescriptors() throws Exception {
        Map<Long, String> descriptors = new HashMap<>();
        Pattern pattern = Pattern.compile("\\.\\?AV([^\\x00]+)@@\\x00");
        for (MemoryBlock block : currentProgram.getMemory().getBlocks()) {
            if (block.isExecute() || !block.isInitialized()) {
                continue;
            }
            byte[] rawBytes = new byte[(int) block.getSize()];
            block.getBytes(block.getStart(), rawBytes);
            Matcher matcher = pattern.matcher(new String(rawBytes, StandardCharsets.ISO_8859_1));
            while (matcher.find()) {
                long address = block.getStart().getOffset() + matcher.start() - DESCRIPTOR_NAME_OFFSET;
                descriptors.put(address, matcher.group(1).replaceAll("[^A-Za-z0-9_]", "_"));
            }
        }
        return descriptors;
    }

    private Map<Long, String> findReferrers(Map<Long, String> targets, int pointerOffset, boolean requireZeroSignature) throws Exception {
        Map<Long, String> referrers = new HashMap<>();
        Memory memory = currentProgram.getMemory();
        for (MemoryBlock block : memory.getBlocks()) {
            if (block.isExecute() || !block.isInitialized()) {
                continue;
            }
            for (long offset = 0; offset + pointerOffset + 4 <= block.getSize(); offset += 4) {
                Address address = block.getStart().add(offset);
                long value = memory.getInt(address.add(pointerOffset)) & 0xFFFFFFFFL;
                if (targets.containsKey(value) && (!requireZeroSignature || memory.getInt(address) == 0)) {
                    referrers.put(address.getOffset(), targets.get(value));
                }
            }
        }
        return referrers;
    }

    private void labelVirtualTables() throws Exception {
        Map<Long, String> descriptors = findTypeDescriptors();
        Map<Long, String> locators = findReferrers(descriptors, LOCATOR_DESCRIPTOR_OFFSET, true);
        Map<Long, String> tables = findReferrers(locators, 0, false);
        SymbolTable symbolTable = currentProgram.getSymbolTable();
        for (Map.Entry<Long, String> table : tables.entrySet()) {
            Namespace namespace = symbolTable.getNamespace(table.getValue(), currentProgram.getGlobalNamespace());
            if (namespace == null) {
                namespace = symbolTable.createClass(currentProgram.getGlobalNamespace(), table.getValue(), SourceType.ANALYSIS);
            }
            createLabel(toAddr(table.getKey() + 4), "vftable", namespace, true, SourceType.USER_DEFINED);
        }
        println("RTTI recovery: " + descriptors.size() + " type descriptors, " + tables.size() + " vftables labeled");
    }
}
