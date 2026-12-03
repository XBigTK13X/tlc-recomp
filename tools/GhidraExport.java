import java.io.File;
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
import ghidra.program.model.listing.Data;
import ghidra.program.model.listing.DataIterator;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.FunctionIterator;
import ghidra.program.model.listing.Listing;
import ghidra.program.model.symbol.Reference;
import ghidra.program.model.symbol.ReferenceManager;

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
        String outDirPath = scriptArgs.length > 0 ? scriptArgs[0] : "decomp_out";
        File outDir = new File(outDirPath);
        if (!outDir.exists()) {
            outDir.mkdirs();
        }

        DecompInterface decomp = new DecompInterface();
        decomp.openProgram(currentProgram);

        Map<String, String> stringMap = collectStrings();
        List<String> cChunks = new ArrayList<>();
        List<String> indexJsonEntries = new ArrayList<>();

        FunctionIterator funcIter = currentProgram.getFunctionManager().getFunctions(true);
        while (funcIter.hasNext() && !monitor.isCancelled()) {
            Function func = funcIter.next();
            String entryAddr = func.getEntryPoint().toString();
            String funcName = func.getName();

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

        try (PrintWriter cWriter = new PrintWriter(new FileWriter(new File(outDir, "rr32_decompiled.c")))) {
            cWriter.print(String.join("\n\n", cChunks));
        }

        try (PrintWriter idxWriter = new PrintWriter(new FileWriter(new File(outDir, "rr32_index.json")))) {
            idxWriter.println("[");
            idxWriter.println(String.join(",\n", indexJsonEntries));
            idxWriter.println("]");
        }

        List<String> sortedAddrs = new ArrayList<>(stringMap.keySet());
        Collections.sort(sortedAddrs);
        List<String> strJsonEntries = new ArrayList<>();
        for (String addrKey : sortedAddrs) {
            strJsonEntries.add("  \"" + escapeJson(addrKey) + "\": \"" + escapeJson(stringMap.get(addrKey)) + "\"");
        }
        try (PrintWriter strWriter = new PrintWriter(new FileWriter(new File(outDir, "rr32_strings.json")))) {
            strWriter.println("{");
            strWriter.println(String.join(",\n", strJsonEntries));
            strWriter.println("}");
        }
    }
}