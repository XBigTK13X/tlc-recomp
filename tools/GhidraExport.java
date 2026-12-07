import java.io.File;
import java.io.FileOutputStream;
import java.io.FileWriter;
import java.io.PrintWriter;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.address.AddressIterator;
import ghidra.program.model.data.Undefined4DataType;
import ghidra.program.model.listing.Data;
import ghidra.program.model.listing.DataIterator;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.Function.FunctionUpdateType;
import ghidra.program.model.listing.FunctionIterator;
import ghidra.program.model.listing.Instruction;
import ghidra.program.model.listing.InstructionIterator;
import ghidra.program.model.listing.Listing;
import ghidra.program.model.listing.ParameterImpl;
import ghidra.program.model.listing.ReturnParameterImpl;
import ghidra.program.model.listing.Variable;
import ghidra.program.model.mem.Memory;
import ghidra.program.model.mem.MemoryBlock;
import ghidra.program.model.scalar.Scalar;
import ghidra.program.model.symbol.Reference;
import ghidra.program.model.symbol.ReferenceIterator;
import ghidra.program.model.symbol.ReferenceManager;
import ghidra.program.model.symbol.SourceType;

public class GhidraExport extends GhidraScript {

    private String escapeJson(String input) {
        StringBuilder sb = new StringBuilder();
        for (int ii = 0; ii < input.length(); ii++) {
            char ch = input.charAt(ii);
            if (ch == '\\') {
                sb.append("\\\\");
            } else if (ch == '"') {
                sb.append("\\\"");
            } else if (ch == '\n') {
                sb.append("\\n");
            } else if (ch == '\r') {
                sb.append("\\r");
            } else if (ch == '\t') {
                sb.append("\\t");
            } else if (ch < 32 || ch > 126) {
                sb.append(String.format("\\u%04x", (int) ch));
            } else {
                sb.append(ch);
            }
        }
        return sb.toString();
    }

    private MemoryBlock findCodeBlock() {
        Memory memory = currentProgram.getMemory();
        for (MemoryBlock block : memory.getBlocks()) {
            if (block.isExecute() && block.isInitialized()) {
                return block;
            }
        }
        return null;
    }

    private boolean looksLikeCodeEntry(Memory memory, Address targetAddr) {
        try {
            int firstByte = memory.getByte(targetAddr) & 0xFF;
            if (firstByte == 0x55 || firstByte == 0x53 || firstByte == 0x56 || firstByte == 0x57) {
                return true;
            }
            if (firstByte == 0x83 || firstByte == 0x81 || firstByte == 0xA1 || firstByte == 0x66) {
                return true;
            }
            if (firstByte == 0x80 || firstByte == 0xC6 || firstByte == 0xC7 || firstByte == 0xE8 || firstByte == 0xE9) {
                return true;
            }
            if (firstByte == 0x68 || firstByte == 0x6A || firstByte == 0xFF || firstByte == 0x33 || firstByte == 0xA0) {
                return true;
            }
        } catch (Exception ex) {
            return false;
        }
        return false;
    }

    private void discoverHiddenFunctions(MemoryBlock codeBlock) {
        if (codeBlock == null) {
            return;
        }
        Memory memory = currentProgram.getMemory();
        Listing listing = currentProgram.getListing();
        long codeStart = codeBlock.getStart().getOffset();
        long codeEnd = codeBlock.getEnd().getOffset();
        Set<Address> candidateAddrs = new HashSet<>();

        for (MemoryBlock block : memory.getBlocks()) {
            if (!block.isInitialized() || block.isExecute()) {
                continue;
            }
            long blockStart = block.getStart().getOffset();
            long blockLen = block.getSize();
            for (long offset = 0; offset + 4 <= blockLen; offset += 2) {
                try {
                    Address curAddr = block.getStart().add(offset);
                    long rawVal = memory.getInt(curAddr) & 0xFFFFFFFFL;
                    if (rawVal >= codeStart && rawVal <= codeEnd) {
                        Address targetAddr = codeBlock.getStart().add(rawVal - codeStart);
                        if (looksLikeCodeEntry(memory, targetAddr)) {
                            candidateAddrs.add(targetAddr);
                        }
                    }
                } catch (Exception ex) {
                }
            }
        }

        InstructionIterator instrIter = listing.getInstructions(codeBlock.getStart(), true);
        while (instrIter.hasNext() && !monitor.isCancelled()) {
            Instruction instr = instrIter.next();
            if (instr.getAddress().getOffset() > codeEnd) {
                break;
            }
            String mnem = instr.getMnemonicString();
            if ("PUSH".equals(mnem) || "MOV".equals(mnem) || "LEA".equals(mnem)) {
                int numOps = instr.getNumOperands();
                for (int opIdx = 0; opIdx < numOps; opIdx++) {
                    Scalar scalarVal = instr.getScalar(opIdx);
                    if (scalarVal != null) {
                        long immVal = scalarVal.getUnsignedValue();
                        if (immVal >= codeStart && immVal <= codeEnd) {
                            Address targetAddr = codeBlock.getStart().add(immVal - codeStart);
                            if (looksLikeCodeEntry(memory, targetAddr)) {
                                candidateAddrs.add(targetAddr);
                            }
                        }
                    }
                }
            } else if ("CALL".equals(mnem)) {
                Address[] flows = instr.getFlows();
                for (Address flowAddr : flows) {
                    long flowOff = flowAddr.getOffset();
                    if (flowOff >= codeStart && flowOff <= codeEnd) {
                        candidateAddrs.add(flowAddr);
                    }
                }
            }
        }

        int createdCount = 0;
        for (Address targetAddr : candidateAddrs) {
            if (monitor.isCancelled()) {
                break;
            }
            if (listing.getInstructionAt(targetAddr) == null) {
                disassemble(targetAddr);
            }
            if (getFunctionAt(targetAddr) == null && getFunctionContaining(targetAddr) == null) {
                Function created = createFunction(targetAddr, null);
                if (created != null) {
                    createdCount++;
                }
            }
        }
        println("Pass 1A: discovered " + candidateAddrs.size() + " code targets, created " + createdCount + " new functions");
    }

    private int inferCleanupBytesAfterCall(Instruction callInstr) {
        Instruction nextInstr = callInstr.getNext();
        if (nextInstr == null) {
            return 0;
        }
        String mnem = nextInstr.getMnemonicString();
        if ("ADD".equals(mnem) && nextInstr.getNumOperands() == 2) {
            String opZero = nextInstr.getDefaultOperandRepresentation(0);
            if ("ESP".equalsIgnoreCase(opZero)) {
                Scalar immScalar = nextInstr.getScalar(1);
                if (immScalar != null) {
                    int val = (int) immScalar.getUnsignedValue();
                    if (val > 0 && val <= 48 && (val % 4) == 0) {
                        return val;
                    }
                }
            }
        } else if ("POP".equals(mnem) && nextInstr.getNumOperands() == 1) {
            String opZero = nextInstr.getDefaultOperandRepresentation(0);
            if ("ECX".equalsIgnoreCase(opZero) || "EAX".equalsIgnoreCase(opZero) || "EDX".equalsIgnoreCase(opZero)) {
                int totalBytes = 4;
                Instruction secondInstr = nextInstr.getNext();
                if (secondInstr != null && "POP".equals(secondInstr.getMnemonicString())) {
                    String opSecond = secondInstr.getDefaultOperandRepresentation(0);
                    if ("ECX".equalsIgnoreCase(opSecond) || "EDX".equalsIgnoreCase(opSecond)) {
                        totalBytes += 4;
                    }
                }
                return totalBytes;
            }
        }
        return 0;
    }

    private int inferStdcallRetBytes(Function func) {
        Listing listing = currentProgram.getListing();
        InstructionIterator instrIter = listing.getInstructions(func.getBody(), true);
        while (instrIter.hasNext()) {
            Instruction instr = instrIter.next();
            if ("RET".equals(instr.getMnemonicString()) && instr.getNumOperands() == 1) {
                Scalar immScalar = instr.getScalar(0);
                if (immScalar != null) {
                    int val = (int) immScalar.getUnsignedValue();
                    if (val > 0 && val <= 48 && (val % 4) == 0) {
                        return val;
                    }
                }
            }
        }
        return 0;
    }

    private void recoverFunctionSignatures(MemoryBlock codeBlock) {
        if (codeBlock == null) {
            return;
        }
        Listing listing = currentProgram.getListing();
        ReferenceManager refMgr = currentProgram.getReferenceManager();
        long codeStart = codeBlock.getStart().getOffset();
        long codeEnd = codeBlock.getEnd().getOffset();
        int updatedCount = 0;

        FunctionIterator funcIter = currentProgram.getFunctionManager().getFunctions(true);
        while (funcIter.hasNext() && !monitor.isCancelled()) {
            Function func = funcIter.next();
            if (func.isExternal() || func.isThunk()) {
                continue;
            }
            long entryOff = func.getEntryPoint().getOffset();
            if (entryOff < codeStart || entryOff > codeEnd) {
                continue;
            }

            int stdcallBytes = inferStdcallRetBytes(func);
            int maxCdeclBytes = 0;
            ReferenceIterator refIter = refMgr.getReferencesTo(func.getEntryPoint());
            while (refIter.hasNext()) {
                Reference refItem = refIter.next();
                if (!refItem.getReferenceType().isCall()) {
                    continue;
                }
                Instruction callInstr = listing.getInstructionAt(refItem.getFromAddress());
                if (callInstr != null) {
                    int cleaned = inferCleanupBytesAfterCall(callInstr);
                    if (cleaned > maxCdeclBytes) {
                        maxCdeclBytes = cleaned;
                    }
                }
            }

            int paramCount = 0;
            String convName = "__cdecl";
            if (stdcallBytes > 0) {
                paramCount = stdcallBytes / 4;
                convName = "__stdcall";
            } else if (maxCdeclBytes > 0) {
                paramCount = maxCdeclBytes / 4;
                convName = "__cdecl";
            }

            boolean needUpdate = true;
            if (needUpdate) {
                try {
                    List<Variable> paramList = new ArrayList<>();
                    int finalParams = paramCount > 0 ? paramCount : func.getParameterCount();
                    for (int ii = 0; ii < finalParams; ii++) {
                        paramList.add(new ParameterImpl("arg_" + (ii + 1), Undefined4DataType.dataType, currentProgram));
                    }
                    ReturnParameterImpl retParam = new ReturnParameterImpl(Undefined4DataType.dataType, currentProgram);
                    func.updateFunction(
                        convName,
                        retParam,
                        paramList,
                        FunctionUpdateType.DYNAMIC_STORAGE_ALL_PARAMS,
                        true,
                        SourceType.USER_DEFINED
                    );
                    updatedCount++;
                } catch (Exception ex) {
                }
            }
        }
        println("Pass 1B: recovered signatures for " + updatedCount + " functions");
    }

    private String filePrefix;

    private void exportSectionsAndData(File outDir) throws Exception {
        Memory memory = currentProgram.getMemory();
        List<String> secEntries = new ArrayList<>();
        for (MemoryBlock block : memory.getBlocks()) {
            String blockName = block.getName();
            long startAddr = block.getStart().getOffset();
            long blockSize = block.getSize();
            StringBuilder entry = new StringBuilder();
            entry.append("  {\n");
            entry.append("    \"name\": \"").append(escapeJson(blockName)).append("\",\n");
            entry.append("    \"start\": ").append(startAddr).append(",\n");
            entry.append("    \"size\": ").append(blockSize).append(",\n");
            entry.append("    \"initialized\": ").append(block.isInitialized()).append(",\n");
            entry.append("    \"execute\": ").append(block.isExecute()).append(",\n");
            entry.append("    \"write\": ").append(block.isWrite()).append("\n");
            entry.append("  }");
            secEntries.add(entry.toString());

            if ("DATA".equalsIgnoreCase(blockName) && block.isInitialized()) {
                byte[] rawBytes = new byte[(int) blockSize];
                block.getBytes(block.getStart(), rawBytes);
                try (FileOutputStream fos = new FileOutputStream(new File(outDir, filePrefix + "_data.bin"))) {
                    fos.write(rawBytes);
                }
            }
        }
        try (PrintWriter secWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_sections.json")))) {
            secWriter.println("[");
            secWriter.println(String.join(",\n", secEntries));
            secWriter.println("]");
        }

        List<String> globalEntries = new ArrayList<>();
        Listing listing = currentProgram.getListing();
        DataIterator dataIter = listing.getDefinedData(true);
        while (dataIter.hasNext()) {
            Data dataItem = dataIter.next();
            long dataAddr = dataItem.getAddress().getOffset();
            int dataLen = dataItem.getLength();
            String typeName = dataItem.getDataType().getName();
            StringBuilder gentry = new StringBuilder();
            gentry.append("  {\"offset\": ").append(dataAddr)
                  .append(", \"size\": ").append(dataLen)
                  .append(", \"type\": \"").append(escapeJson(typeName)).append("\"}");
            globalEntries.add(gentry.toString());
        }
        try (PrintWriter globWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_globals.json")))) {
            globWriter.println("[");
            globWriter.println(String.join(",\n", globalEntries));
            globWriter.println("]");
        }
    }

    private Map<String, String> collectStrings() {
        Map<String, String> stringMap = new HashMap<>();
        Listing listing = currentProgram.getListing();
        DataIterator dataIter = listing.getDefinedData(true);
        while (dataIter.hasNext()) {
            Data dataItem = dataIter.next();
            if (dataItem.hasStringValue()) {
                Object val = dataItem.getValue();
                if (val != null) {
                    stringMap.put(dataItem.getAddress().toString(), val.toString());
                }
            }
        }
        return stringMap;
    }

    private List<String> collectFunctionStrings(Function func, Map<String, String> stringMap) {
        List<String> foundStrings = new ArrayList<>();
        ReferenceManager refMgr = currentProgram.getReferenceManager();
        AddressIterator addrIter = func.getBody().getAddresses(true);
        while (addrIter.hasNext()) {
            Address curAddr = addrIter.next();
            Reference[] refs = refMgr.getReferencesFrom(curAddr);
            for (Reference refItem : refs) {
                String targetAddr = refItem.getToAddress().toString();
                if (stringMap.containsKey(targetAddr)) {
                    String textVal = stringMap.get(targetAddr);
                    if (!foundStrings.contains(textVal)) {
                        foundStrings.add(textVal);
                    }
                }
            }
        }
        return foundStrings;
    }

    @Override
    public void run() throws Exception {
        String[] scriptArgs = getScriptArgs();
        if (scriptArgs.length != 2) {
            throw new IllegalArgumentException("usage: GhidraExport.java <output_dir> <file_prefix>");
        }
        String outDirPath = scriptArgs[0];
        filePrefix = scriptArgs[1];
        File outDir = new File(outDirPath);
        if (!outDir.exists()) {
            outDir.mkdirs();
        }

        MemoryBlock codeBlock = findCodeBlock();
        discoverHiddenFunctions(codeBlock);
        recoverFunctionSignatures(codeBlock);
        exportSectionsAndData(outDir);

        DecompInterface decomp = new DecompInterface();
        decomp.openProgram(currentProgram);

        Map<String, String> stringMap = collectStrings();
        List<String> cChunks = new ArrayList<>();
        List<String> indexJsonEntries = new ArrayList<>();
        List<String> symbolJsonEntries = new ArrayList<>();

        FunctionIterator funcIter = currentProgram.getFunctionManager().getFunctions(true);
        while (funcIter.hasNext() && !monitor.isCancelled()) {
            Function func = funcIter.next();
            String entryAddr = func.getEntryPoint().toString();
            long entryOff = func.getEntryPoint().getOffset();
            String funcName = func.getName();
            String convName = func.getCallingConventionName();
            int paramCount = func.getParameterCount();

            StringBuilder symEntry = new StringBuilder();
            symEntry.append("  {\n");
            symEntry.append("    \"name\": \"").append(escapeJson(funcName)).append("\",\n");
            symEntry.append("    \"address\": \"").append(escapeJson(entryAddr)).append("\",\n");
            symEntry.append("    \"offset\": ").append(entryOff).append(",\n");
            symEntry.append("    \"calling_convention\": \"").append(escapeJson(convName)).append("\",\n");
            symEntry.append("    \"param_count\": ").append(paramCount).append(",\n");
            symEntry.append("    \"is_external\": ").append(func.isExternal()).append(",\n");
            symEntry.append("    \"is_thunk\": ").append(func.isThunk()).append("\n");
            symEntry.append("  }");
            symbolJsonEntries.add(symEntry.toString());

            if (func.isExternal()) {
                continue;
            }

            DecompileResults res = decomp.decompileFunction(func, 30, monitor);
            if (res == null || !res.decompileCompleted()) {
                continue;
            }

            String cCode = res.getDecompiledFunction().getC();
            List<String> refStrings = collectFunctionStrings(func, stringMap);

            Set<String> calledSet = new HashSet<>();
            for (Function callee : func.getCalledFunctions(monitor)) {
                calledSet.add(callee.getName());
            }
            List<String> calledList = new ArrayList<>(calledSet);
            Collections.sort(calledList);

            Set<String> callerSet = new HashSet<>();
            for (Function caller : func.getCallingFunctions(monitor)) {
                callerSet.add(caller.getName());
            }
            List<String> callerList = new ArrayList<>(callerSet);
            Collections.sort(callerList);

            String stringsJoined = refStrings.isEmpty() ? "none" : String.join(", ", refStrings);
            String callsJoined = calledList.isEmpty() ? "none" : String.join(", ", calledList);

            String header = String.join("\n",
                "/* ============================================================",
                " * Function: " + funcName + " @ " + entryAddr,
                " * Strings: " + stringsJoined,
                " * Calls: " + callsJoined,
                " * ============================================================ */"
            );
            cChunks.add(header + "\n" + cCode);

            StringBuilder jsonEntry = new StringBuilder();
            jsonEntry.append("  {\n");
            jsonEntry.append("    \"name\": \"").append(escapeJson(funcName)).append("\",\n");
            jsonEntry.append("    \"address\": \"").append(escapeJson(entryAddr)).append("\",\n");
            jsonEntry.append("    \"size\": ").append(func.getBody().getNumAddresses()).append(",\n");
            jsonEntry.append("    \"param_count\": ").append(paramCount).append(",\n");
            jsonEntry.append("    \"strings\": [");
            for (int ii = 0; ii < refStrings.size(); ii++) {
                if (ii > 0) {
                    jsonEntry.append(", ");
                }
                jsonEntry.append("\"").append(escapeJson(refStrings.get(ii))).append("\"");
            }
            jsonEntry.append("],\n");
            jsonEntry.append("    \"calls\": [");
            for (int ii = 0; ii < calledList.size(); ii++) {
                if (ii > 0) {
                    jsonEntry.append(", ");
                }
                jsonEntry.append("\"").append(escapeJson(calledList.get(ii))).append("\"");
            }
            jsonEntry.append("],\n");
            jsonEntry.append("    \"called_by\": [");
            for (int ii = 0; ii < callerList.size(); ii++) {
                if (ii > 0) {
                    jsonEntry.append(", ");
                }
                jsonEntry.append("\"").append(escapeJson(callerList.get(ii))).append("\"");
            }
            jsonEntry.append("]\n");
            jsonEntry.append("  }");
            indexJsonEntries.add(jsonEntry.toString());
        }

        String fullC = String.join("\n\n", cChunks);
        try (PrintWriter cWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_decompiled.c")))) {
            cWriter.print(fullC);
        }
        try (PrintWriter liftWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_lifted.c")))) {
            liftWriter.print(fullC);
        }

        try (PrintWriter idxWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_index.json")))) {
            idxWriter.println("[");
            idxWriter.println(String.join(",\n", indexJsonEntries));
            idxWriter.println("]");
        }

        try (PrintWriter symWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_symbols.json")))) {
            symWriter.println("[");
            symWriter.println(String.join(",\n", symbolJsonEntries));
            symWriter.println("]");
        }

        List<String> sortedAddrs = new ArrayList<>(stringMap.keySet());
        Collections.sort(sortedAddrs);
        List<String> strJsonEntries = new ArrayList<>();
        for (String addrKey : sortedAddrs) {
            strJsonEntries.add("  \"" + escapeJson(addrKey) + "\": \"" + escapeJson(stringMap.get(addrKey)) + "\"");
        }
        try (PrintWriter strWriter = new PrintWriter(new FileWriter(new File(outDir, filePrefix + "_strings.json")))) {
            strWriter.println("{");
            strWriter.println(String.join(",\n", strJsonEntries));
            strWriter.println("}");
        }
    }
}
