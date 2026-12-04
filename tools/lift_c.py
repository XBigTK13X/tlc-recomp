import json
import os
import re
import sys

GAME_CODE_LIMIT = 0x0042CB48

TYPE_SIZE_MAP = {
    "char": (1, "G_CHAR"),
    "CHAR": (1, "G_CHAR"),
    "byte": (1, "G_U8"),
    "BYTE": (1, "G_U8"),
    "undefined": (1, "G_U8"),
    "undefined1": (1, "G_U8"),
    "bool": (1, "G_U8"),
    "short": (2, "G_S16"),
    "ushort": (2, "G_U16"),
    "WORD": (2, "G_U16"),
    "ATOM": (2, "G_U16"),
    "undefined2": (2, "G_U16"),
    "int": (4, "G_S32"),
    "int3": (4, "G_S32"),
    "uint3": (4, "G_U32"),
    "INT_PTR": (4, "G_S32"),
    "UINT_PTR": (4, "G_U32"),
    "SIZE_T": (4, "G_U32"),
    "PLONG": (4, "G_U32"),
    "LPOVERLAPPED": (4, "G_U32"),
    "LPSECURITY_ATTRIBUTES": (4, "G_U32"),
    "LPTIMECAPS": (4, "G_U32"),
    "INT": (4, "G_S32"),
    "LONG": (4, "G_S32"),
    "LPARAM": (4, "G_S32"),
    "LRESULT": (4, "G_S32"),
    "uint": (4, "G_U32"),
    "UINT": (4, "G_U32"),
    "ulong": (4, "G_U32"),
    "DWORD": (4, "G_U32"),
    "WPARAM": (4, "G_U32"),
    "MMRESULT": (4, "G_U32"),
    "COLORREF": (4, "G_U32"),
    "undefined3": (4, "G_U32"),
    "undefined4": (4, "G_U32"),
    "void": (1, "G_U8"),
    "code": (4, "G_U32"),
    "HWND": (4, "G_U32"),
    "HDC": (4, "G_U32"),
    "HMODULE": (4, "G_U32"),
    "HINSTANCE": (4, "G_U32"),
    "HGLOBAL": (4, "G_U32"),
    "HRSRC": (4, "G_U32"),
    "HBITMAP": (4, "G_U32"),
    "HPALETTE": (4, "G_U32"),
    "HWAVEOUT": (4, "G_U32"),
    "HMENU": (4, "G_U32"),
    "HICON": (4, "G_U32"),
    "HCURSOR": (4, "G_U32"),
    "HBRUSH": (4, "G_U32"),
    "HGDIOBJ": (4, "G_U32"),
    "HANDLE": (4, "G_U32"),
    "FARPROC": (4, "G_U32"),
    "LPVOID": (4, "G_U32"),
    "LPCVOID": (4, "G_U32"),
    "LPSTR": (4, "G_U32"),
    "LPCSTR": (4, "G_U32"),
    "LPBYTE": (4, "G_U32"),
    "LPRECT": (4, "G_U32"),
    "LPPOINT": (4, "G_U32"),
    "LPMSG": (4, "G_U32"),
    "LPWAVEHDR": (4, "G_U32"),
    "LPCWAVEFORMATEX": (4, "G_U32"),
    "LPPALETTEENTRY": (4, "G_U32"),
    "LPLOGPALETTE": (4, "G_U32"),
    "LPPAINTSTRUCT": (4, "G_U32"),
    "LPOSVERSIONINFOA": (4, "G_U32"),
    "LPSYSTEMTIME": (4, "G_U32"),
    "BOOL": (4, "G_U32"),
    "PALETTEENTRY": (4, None),
    "tagPALETTEENTRY": (4, None),
    "RECT": (16, None),
    "tagRECT": (16, None),
    "POINT": (8, None),
    "tagPOINT": (8, None),
    "MSG": (28, None),
    "tagMSG": (28, None),
    "WNDCLASSEXA": (48, None),
    "PAINTSTRUCT": (64, None),
    "tagPAINTSTRUCT": (64, None),
    "_OSVERSIONINFOA": (148, None),
    "_SYSTEMTIME": (16, None),
    "LOGPALETTE": (1028, None),
    "tagLOGPALETTE": (1028, None),
}

STRUCT_TYPES = {
    "PALETTEENTRY",
    "tagPALETTEENTRY",
    "RECT",
    "tagRECT",
    "POINT",
    "tagPOINT",
    "MSG",
    "tagMSG",
    "WNDCLASSEXA",
    "PAINTSTRUCT",
    "tagPAINTSTRUCT",
    "_OSVERSIONINFOA",
    "_SYSTEMTIME",
    "LOGPALETTE",
    "tagLOGPALETTE",
}

LP_STRUCT_MAP = {
    "LPRECT": "RECT",
    "LPPOINT": "POINT",
    "LPMSG": "MSG",
    "LPPALETTEENTRY": "PALETTEENTRY",
    "LPLOGPALETTE": "LOGPALETTE",
    "LPPAINTSTRUCT": "PAINTSTRUCT",
    "LPOSVERSIONINFOA": "_OSVERSIONINFOA",
    "LPSYSTEMTIME": "_SYSTEMTIME",
}

CALL_CONVS = {"__cdecl", "__stdcall", "__fastcall", "__thiscall", "__register"}

TOKEN_RE = re.compile(
    r"""
    (?P<comment>/\*.*?\*/|//[^\n]*)
    |(?P<string>"(?:\\.|[^"\\])*")
    |(?P<char>'(?:\\.|[^'\\])*')
    |(?P<hex>0[xX][0-9a-fA-F]+[uUlL]*)
    |(?P<num>\d+[uUlL]*)
    |(?P<op><<=|>>=|->|==|!=|<=|>=|&&|\|\||\+\+|--|<<|>>|\+=|-=|\*=|/=|%=|&=|\|=|\^=)
    |(?P<ident>[A-Za-z_][A-Za-z0-9_]*)
    |(?P<punct>[()\[\]{};,.?:~!*&+\-/%<>=|^])
    |(?P<ws>\s+)
    """,
    re.VERBOSE | re.DOTALL,
)


def tokenize_c(source):
    tokens = []
    for match in TOKEN_RE.finditer(source):
        kind = match.lastgroup
        if kind in ("comment", "ws"):
            continue
        tokens.append((kind, match.group(0)))
    return tokens


def find_matching(tokens, start_idx, open_tok, close_tok):
    depth = 0
    for idx in range(start_idx, len(tokens)):
        val = tokens[idx][1]
        if val == open_tok:
            depth += 1
        elif val == close_tok:
            depth -= 1
            if depth == 0:
                return idx
    return -1


def parse_type_tokens(type_toks):
    cleaned = [tok for tok in type_toks if tok not in ("const", "volatile", "struct", "unsigned", "signed") and tok not in CALL_CONVS]
    stars = sum(1 for tok in cleaned if tok == "*")
    base_parts = [tok for tok in cleaned if tok != "*"]
    if not base_parts:
        base_name = "uint"
    else:
        base_name = base_parts[-1]
    if stars > 0:
        if stars > 1:
            return ("gptr_t", stars, 4, "G_U32", base_name)
        info = TYPE_SIZE_MAP.get(base_name, (4, "G_U32"))
        return ("gptr_t", stars, info[0], info[1], base_name)
    if base_name in LP_STRUCT_MAP:
        struct_name = LP_STRUCT_MAP[base_name]
        info = TYPE_SIZE_MAP.get(struct_name, (4, None))
        return ("gptr_t", 1, info[0], info[1], struct_name)
    info = TYPE_SIZE_MAP.get(base_name, (4, "G_U32"))
    return (base_name, 0, info[0], info[1], base_name)


def global_access_info(sym_name, globals_map):
    if not sym_name.startswith(("DAT_", "_DAT_", "PTR_", "s_", "u_")):
        return None
    hex_match = re.search(r"([0-9a-fA-F]{8})$", sym_name)
    if not hex_match:
        return None
    va = int(hex_match.group(1), 16)
    if sym_name.startswith("s_") or sym_name.startswith("u_"):
        return (va, "str", 1, "G_CHAR", 1, "G_CHAR")
    ginfo = globals_map.get(va)
    if sym_name.startswith("PTR_") or (ginfo is not None and "*" in ginfo["type"]):
        if ginfo is not None and "*" in ginfo["type"]:
            ptoks = [tok[1] for tok in tokenize_c(ginfo["type"])]
            _, stars, pelem_size, pmacro, _ = parse_type_tokens(ptoks)
            if stars > 1:
                pelem_size = 4
                pmacro = "G_U32"
            elif pmacro is None:
                pmacro = "G_U32"
            return (va, "ptr", 4, "G_U32", pelem_size, pmacro)
        return (va, "ptr", 4, "G_U32", 1, "G_U8")
    if ginfo is not None:
        gsize = ginfo["size"]
        gtype = ginfo["type"]
        if gsize == 1:
            macro = "G_CHAR" if "char" in gtype.lower() else "G_U8"
            return (va, "data", 1, macro, 1, macro)
        if gsize == 2:
            macro = "G_U16" if ("ushort" in gtype.lower() or "word" in gtype.lower()) else "G_S16"
            return (va, "data", 2, macro, 2, macro)
        if gsize == 4:
            macro = "G_S32" if gtype == "int" else "G_U32"
            return (va, "data", 4, macro, 4, macro)
    return (va, "data", 1, "G_U32", 1, "G_U32")


def macro_for_type_str(type_str):
    toks = [tok[1] for tok in tokenize_c(type_str)]
    _, stars, elem_size, macro, base_name = parse_type_tokens(toks)
    if stars > 1:
        return ("G_U32", 4, base_name)
    if macro is None:
        return ("G_U32", elem_size, base_name)
    return (macro, elem_size, base_name)


def emit_data_c(data_bin_path, out_data_c):
    with open(data_bin_path, "rb") as bin_file:
        raw_bytes = bin_file.read()
    lines = [
        '#include <stdint.h>',
        '#include "hal.h"',
        '',
        'static const uint8_t rr32_data_section[%d] = {' % len(raw_bytes),
    ]
    for offset in range(0, len(raw_bytes), 16):
        chunk = raw_bytes[offset:offset + 16]
        lines.append("    " + ", ".join("0x%02X" % byte_val for byte_val in chunk) + ",")
    lines.append("};")
    lines.append("")
    lines.append("void rr32_load_initial_data(void) {")
    lines.append("    hal_load_pe_section(0x00440000U, rr32_data_section, (uint32_t)sizeof(rr32_data_section));")
    lines.append("}")
    lines.append("")
    with open(out_data_c, "w", encoding="utf-8") as out_file:
        out_file.write("\n".join(lines))


def parse_functions(lifted_path):
    with open(lifted_path, "r", encoding="utf-8") as lifted_file:
        content = lifted_file.read()
    parts = content.split("/* ============================================================")
    parsed = []
    for part in parts[1:]:
        hdr_match = re.search(r"Function:\s*(\w+)\s*@\s*([0-9a-fA-F]+)", part)
        if not hdr_match:
            continue
        func_name = hdr_match.group(1)
        func_va = int(hdr_match.group(2), 16)
        end_hdr = part.find("*/")
        if end_hdr == -1:
            continue
        body_part = part[end_hdr + 2:].strip()
        if not body_part:
            continue
        parsed.append((func_va, func_name, body_part))
    return parsed


def split_signature_and_body(raw_func):
    cleaned = re.sub(r"/\*.*?\*/", "", raw_func, flags=re.DOTALL).strip()
    brace_pos = cleaned.find("{")
    if brace_pos == -1:
        return None, None
    sig_str = cleaned[:brace_pos].strip()
    last_brace = cleaned.rfind("}")
    if last_brace == -1:
        return None, None
    body_str = cleaned[brace_pos + 1:last_brace]
    return sig_str, body_str


def parse_signature(sig_str, func_name):
    paren_open = sig_str.find("(")
    paren_close = sig_str.rfind(")")
    if paren_open == -1 or paren_close == -1:
        return ("uint32_t", [], False)
    ret_part = sig_str[:paren_open].strip()
    if ret_part.endswith(func_name):
        ret_part = ret_part[:-len(func_name)].strip()
    ret_toks = [tok[1] for tok in tokenize_c(ret_part)]
    ret_c_type, ret_stars, _, _, _ = parse_type_tokens(ret_toks)
    ret_c_type = "uint32_t"
    is_void = False

    params_str = sig_str[paren_open + 1:paren_close].strip()
    params = []
    if params_str and params_str != "void":
        for raw_param in params_str.split(","):
            ptoks = [tok[1] for tok in tokenize_c(raw_param)]
            if not ptoks or ptoks == ["..."]:
                continue
            pname = ptoks[-1]
            type_toks = ptoks[:-1]
            c_type, stars, elem_size, elem_macro, base_name = parse_type_tokens(type_toks)
            params.append({
                "name": pname,
                "c_type": "uint32_t",
                "is_ptr": stars > 0,
                "stars": stars,
                "elem_size": elem_size,
                "elem_macro": elem_macro,
                "base_name": base_name,
                "is_stack": False,
                "array_len": 0,
            })
    return (ret_c_type, params, is_void)


def parse_locals_and_stmts(body_str):
    lines = body_str.splitlines()
    decl_lines = []
    stmt_start = 0
    in_decls = True
    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped:
            if in_decls and decl_lines:
                stmt_start = idx + 1
                in_decls = False
            continue
        if in_decls:
            is_decl = (
                stripped.endswith(";")
                and "(" not in stripped
                and "=" not in stripped
                and not stripped.startswith("return")
                and not stripped.startswith("goto")
                and not stripped.startswith("break")
                and not stripped.startswith("continue")
                and not stripped.endswith(":")
            )
            if is_decl:
                decl_lines.append(stripped)
                stmt_start = idx + 1
            else:
                in_decls = False
                stmt_start = idx
                break
    locals_list = []
    for dline in decl_lines:
        dtoks = [tok[1] for tok in tokenize_c(dline[:-1])]
        if len(dtoks) < 2:
            continue
        array_len = 0
        if len(dtoks) >= 4 and dtoks[-1] == "]" and dtoks[-3] == "[":
            try:
                array_len = int(dtoks[-2], 0)
            except ValueError:
                array_len = 1
            vname = dtoks[-4]
            type_toks = dtoks[:-4]
        else:
            vname = dtoks[-1]
            type_toks = dtoks[:-1]
        c_type, stars, elem_size, elem_macro, base_name = parse_type_tokens(type_toks)
        locals_list.append({
            "name": vname,
            "c_type": "gptr_t" if stars > 0 else c_type,
            "is_ptr": stars > 0,
            "stars": stars,
            "elem_size": elem_size,
            "elem_macro": elem_macro,
            "base_name": base_name,
            "is_stack": array_len > 0 or (base_name in STRUCT_TYPES and stars == 0),
            "array_len": array_len,
        })
    stmt_text = "\n".join(lines[stmt_start:])
    return locals_list, stmt_text


def looks_like_type_cast(tokens, lparen_idx, rparen_idx):
    if rparen_idx <= lparen_idx + 1:
        return False
    inner = [tok[1] for tok in tokens[lparen_idx + 1:rparen_idx]]
    valid_words = set(TYPE_SIZE_MAP.keys()) | {"const", "volatile", "struct", "unsigned", "signed", "long", "double", "float", "*", "gptr_t"} | CALL_CONVS
    has_type = False
    for tok in inner:
        if tok not in valid_words:
            return False
        if tok != "*":
            has_type = True
    return has_type


def is_unary_context(tokens, idx):
    if idx == 0:
        return True
    prev_val = tokens[idx - 1][1]
    if prev_val in ("(", "[", "{", "}", ";", ",", "=", "+=", "-=", "*=", "/=", "&=", "|=", "^=", "==", "!=", "<", ">", "<=", ">=", "&&", "||", "!", "~", "?", ":", "+", "-", "*", "/", "%", "return", "case"):
        return True
    if prev_val == ")":
        depth = 0
        for back_idx in range(idx - 1, -1, -1):
            bval = tokens[back_idx][1]
            if bval == ")":
                depth += 1
            elif bval == "(":
                depth -= 1
                if depth == 0:
                    return looks_like_type_cast(tokens, back_idx, idx - 1)
    return False


def find_expr_end(tokens, start_idx):
    idx = start_idx
    if idx >= len(tokens):
        return idx
    val = tokens[idx][1]
    if val == "(":
        close_idx = find_matching(tokens, idx, "(", ")")
        if close_idx != -1:
            if looks_like_type_cast(tokens, idx, close_idx):
                return find_expr_end(tokens, close_idx + 1)
            idx = close_idx + 1
    elif val in ("*", "&", "-", "+", "~", "!"):
        return find_expr_end(tokens, idx + 1)
    else:
        idx += 1
    while idx < len(tokens):
        nxt = tokens[idx][1]
        if nxt == "(":
            close_idx = find_matching(tokens, idx, "(", ")")
            if close_idx == -1:
                break
            idx = close_idx + 1
        elif nxt == "[":
            close_idx = find_matching(tokens, idx, "[", "]")
            if close_idx == -1:
                break
            idx = close_idx + 1
        elif nxt in (".", "->") and idx + 1 < len(tokens):
            idx += 2
        else:
            break
    return idx


def split_call_args(tokens, lparen_idx, rparen_idx):
    args = []
    cur_start = lparen_idx + 1
    depth = 0
    for idx in range(lparen_idx + 1, rparen_idx):
        val = tokens[idx][1]
        if val in ("(", "[", "{"):
            depth += 1
        elif val in (")", "]", "}"):
            depth -= 1
        elif val == "," and depth == 0:
            args.append(tokens[cur_start:idx])
            cur_start = idx + 1
    if cur_start < rparen_idx:
        args.append(tokens[cur_start:rparen_idx])
    return args


def rewrite_tokens(tokens, var_map, func_addr_map, globals_map, is_void, uses_stack):
    out = []
    idx = 0
    total = len(tokens)
    while idx < total:
        kind, val = tokens[idx]

        if kind == "ident" and val == "return":
            semi_idx = idx + 1
            while semi_idx < total and tokens[semi_idx][1] != ";":
                semi_idx += 1
            if semi_idx == idx + 1:
                if uses_stack:
                    out.append("{ hal_stack_restore(_hal_sp_save); return 0; }")
                else:
                    out.append("return 0;")
            else:
                ret_expr = rewrite_tokens(tokens[idx + 1:semi_idx], var_map, func_addr_map, globals_map, is_void, uses_stack)
                if uses_stack:
                    out.append("{ uint32_t _hal_ret_v = (uint32_t)(%s); hal_stack_restore(_hal_sp_save); return _hal_ret_v; }" % ret_expr)
                else:
                    out.append("return (uint32_t)(%s);" % ret_expr)
            idx = semi_idx + 1
            continue

        if kind == "string":
            out.append("0U")
            idx += 1
            continue

        if val == "(" and idx + 2 < total and tokens[idx + 1][1] == "*" and tokens[idx + 2][0] == "ident" and idx + 3 < total and tokens[idx + 3][1] == ")":
            vname = tokens[idx + 2][1]
            vinfo = var_map.get(vname)
            if vinfo is not None and idx + 4 < total and tokens[idx + 4][1] == "[":
                rbrack = find_matching(tokens, idx + 4, "[", "]")
                if rbrack != -1:
                    idx_expr = rewrite_tokens(tokens[idx + 5:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                    base_expr = ("G_U32(%s)" % vname) if vinfo["is_stack"] else vname
                    out.append("G_U32(%s + (uint32_t)((int32_t)(%s) * 4))" % (base_expr, idx_expr))
                    idx = rbrack + 1
                    continue

        if val == "(" and idx + 1 < total and tokens[idx + 1][1] == "*":
            rparen = find_matching(tokens, idx, "(", ")")
            if rparen != -1 and rparen + 1 < total and tokens[rparen + 1][1] == "(":
                call_close = find_matching(tokens, rparen + 1, "(", ")")
                if call_close != -1:
                    inner_fn_toks = tokens[idx + 2:rparen]
                    if len(inner_fn_toks) >= 4 and inner_fn_toks[0][1] == "(" and inner_fn_toks[1][1] == "code" and inner_fn_toks[2][1] == "*" and inner_fn_toks[3][1] == ")":
                        fn_expr_toks = inner_fn_toks[4:]
                    else:
                        fn_expr_toks = inner_fn_toks
                    fn_expr = rewrite_tokens(fn_expr_toks, var_map, func_addr_map, globals_map, is_void, uses_stack)
                    raw_args = split_call_args(tokens, rparen + 1, call_close)
                    rewritten_args = [
                        "(uint32_t)(%s)" % rewrite_tokens(arg_toks, var_map, func_addr_map, globals_map, is_void, uses_stack)
                        for arg_toks in raw_args
                    ]
                    argc = len(rewritten_args)
                    if argc == 0:
                        out.append("rr32_call_indirect_0((uint32_t)(%s))" % fn_expr)
                    else:
                        out.append("rr32_call_indirect_%d((uint32_t)(%s), %s)" % (argc, fn_expr, ", ".join(rewritten_args)))
                    idx = call_close + 1
                    continue

        if val == "*" and is_unary_context(tokens, idx) and idx + 2 < total and tokens[idx + 1][1] == "*" and tokens[idx + 2][1] == "(":
            rparen = find_matching(tokens, idx + 2, "(", ")")
            if rparen != -1 and looks_like_type_cast(tokens, idx + 2, rparen):
                cast_toks = [tok[1] for tok in tokens[idx + 3:rparen]]
                if cast_toks.count("*") >= 2:
                    expr_end = find_expr_end(tokens, rparen + 1)
                    inner_expr = rewrite_tokens(tokens[rparen + 1:expr_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                    base_toks = [tok for tok in cast_toks if tok != "*"]
                    inner_macro, _, _ = macro_for_type_str(" ".join(base_toks + ["*"]))
                    out.append("%s(G_U32(%s))" % (inner_macro, inner_expr))
                    idx = expr_end
                    continue

        if val == "*" and idx + 1 < total and tokens[idx + 1][1] == "(":
            rparen = find_matching(tokens, idx + 1, "(", ")")
            if rparen != -1 and looks_like_type_cast(tokens, idx + 1, rparen):
                cast_toks = [tok[1] for tok in tokens[idx + 2:rparen]]
                if "*" in cast_toks:
                    expr_end = find_expr_end(tokens, rparen + 1)
                    inner_expr = rewrite_tokens(tokens[rparen + 1:expr_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                    macro_name, _, _ = macro_for_type_str(" ".join(cast_toks))
                    out.append("%s(%s)" % (macro_name, inner_expr))
                    idx = expr_end
                    continue

        if val == "(" and idx + 2 < total:
            rparen = find_matching(tokens, idx, "(", ")")
            if rparen != -1 and looks_like_type_cast(tokens, idx, rparen):
                cast_toks = [tok[1] for tok in tokens[idx + 1:rparen]]
                if "*" in cast_toks:
                    out.append("(uint32_t)")
                    idx = rparen + 1
                    continue

        if val == "(" and idx + 3 < total and tokens[idx + 1][1] == "&" and tokens[idx + 2][0] == "ident" and tokens[idx + 3][1] == ")":
            gname = tokens[idx + 2][1]
            ginfo = global_access_info(gname, globals_map)
            if ginfo is not None and idx + 4 < total and tokens[idx + 4][1] == "[":
                rbrack = find_matching(tokens, idx + 4, "[", "]")
                if rbrack != -1:
                    va, _, elem_size, macro, _, _ = ginfo
                    idx_expr = rewrite_tokens(tokens[idx + 5:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                    out.append("%s(0x%08XU + (uint32_t)((int32_t)(%s) * %d))" % (macro, va, idx_expr, elem_size))
                    idx = rbrack + 1
                    continue

        if val == "&" and is_unary_context(tokens, idx) and idx + 1 < total and tokens[idx + 1][0] == "ident":
            target_name = tokens[idx + 1][1]
            if target_name.startswith("LAB_"):
                lab_va = int(target_name[4:], 16)
                out.append("0x%08XU" % lab_va)
                idx += 2
                continue
            ginfo = global_access_info(target_name, globals_map)
            if ginfo is not None:
                va, _, elem_size, _, _, _ = ginfo
                if elem_size > 1 and idx + 2 < total and tokens[idx + 2][1] in ("+", "-"):
                    op_str = tokens[idx + 2][1]
                    rhs_end = find_expr_end(tokens, idx + 3)
                    while rhs_end < total and tokens[rhs_end][1] in ("*", "/", "%"):
                        rhs_end = find_expr_end(tokens, rhs_end + 1)
                    rhs_expr = rewrite_tokens(tokens[idx + 3:rhs_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                    out.append("(0x%08XU %s (uint32_t)((int32_t)(%s) * %d))" % (va, op_str, rhs_expr, elem_size))
                    idx = rhs_end
                    continue
                out.append("0x%08XU" % va)
                idx += 2
                continue
            if target_name in var_map:
                tinfo = var_map[target_name]
                if tinfo["is_ptr"] and idx + 3 < total and tokens[idx + 2][1] == "->":
                    field_name = tokens[idx + 3][1]
                    out.append("(%s + (uint32_t)offsetof(%s, %s))" % (target_name, tinfo["base_name"], field_name))
                    idx += 4
                    continue
                if tinfo["is_stack"] and idx + 3 < total and tokens[idx + 2][1] == ".":
                    field_name = tokens[idx + 3][1]
                    out.append("(%s + (uint32_t)offsetof(%s, %s))" % (target_name, tinfo["base_name"], field_name))
                    idx += 4
                    continue
                if tinfo["is_stack"]:
                    out.append(target_name)
                    idx += 2
                    continue

        if val == "*" and is_unary_context(tokens, idx) and idx + 1 < total and tokens[idx + 1][0] == "ident":
            vname = tokens[idx + 1][1]
            vinfo = var_map.get(vname)
            if vinfo is not None and vinfo["is_ptr"]:
                macro = vinfo["elem_macro"] or "G_U32"
                if idx + 2 < total and tokens[idx + 2][1] == "[":
                    rbrack = find_matching(tokens, idx + 2, "[", "]")
                    if rbrack != -1:
                        idx_expr = rewrite_tokens(tokens[idx + 3:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                        if vinfo["is_stack"] and vinfo["array_len"] > 0:
                            elem_ptr = "G_U32(%s + (uint32_t)((int32_t)(%s) * 4))" % (vname, idx_expr)
                        else:
                            elem_ptr = "G_U32(%s + (uint32_t)((int32_t)(%s) * 4))" % (vname, idx_expr)
                        out.append("%s(%s)" % (macro, elem_ptr))
                        idx = rbrack + 1
                        continue
                out.append("%s(%s)" % (macro, vname))
                idx += 2
                continue
            ginfo = global_access_info(vname, globals_map)
            if ginfo is not None:
                out.append("%s(G_U32(0x%08XU))" % (ginfo[5], ginfo[0]))
                idx += 2
                continue

        if kind == "ident":
            if val.startswith("func_0x") and idx + 1 < total and tokens[idx + 1][1] == "(":
                call_close = find_matching(tokens, idx + 1, "(", ")")
                if call_close != -1:
                    fn_va = int(val[7:], 16)
                    raw_args = split_call_args(tokens, idx + 1, call_close)
                    rewritten_args = [
                        "(uint32_t)(%s)" % rewrite_tokens(arg_toks, var_map, func_addr_map, globals_map, is_void, uses_stack)
                        for arg_toks in raw_args
                    ]
                    argc = len(rewritten_args)
                    if argc == 0:
                        out.append("rr32_call_indirect_0(0x%08XU)" % fn_va)
                    else:
                        out.append("rr32_call_indirect_%d(0x%08XU, %s)" % (argc, fn_va, ", ".join(rewritten_args)))
                    idx = call_close + 1
                    continue

            if val in func_addr_map:
                next_val = tokens[idx + 1][1] if idx + 1 < total else ""
                if next_val != "(":
                    out.append("0x%08XU" % func_addr_map[val])
                    idx += 1
                    continue

            ginfo = global_access_info(val, globals_map)
            if ginfo is not None:
                va, gkind, elem_size, macro, pelem_size, pmacro = ginfo
                if gkind == "str":
                    if idx + 1 < total and tokens[idx + 1][1] == "[":
                        rbrack = find_matching(tokens, idx + 1, "[", "]")
                        if rbrack != -1:
                            idx_expr = rewrite_tokens(tokens[idx + 2:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                            out.append("G_CHAR(0x%08XU + (uint32_t)(%s))" % (va, idx_expr))
                            idx = rbrack + 1
                            continue
                    out.append("0x%08XU" % va)
                    idx += 1
                    continue
                if gkind == "ptr":
                    if idx + 1 < total and tokens[idx + 1][1] == "[":
                        rbrack = find_matching(tokens, idx + 1, "[", "]")
                        if rbrack != -1:
                            idx_expr = rewrite_tokens(tokens[idx + 2:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                            out.append("%s(G_U32(0x%08XU) + (uint32_t)((int32_t)(%s) * %d))" % (pmacro, va, idx_expr, pelem_size))
                            idx = rbrack + 1
                            continue
                    if pelem_size > 1 and idx + 2 < total and tokens[idx + 1][1] in ("+", "-"):
                        casted_to_int = False
                        if idx > 0 and tokens[idx - 1][1] == ")":
                            depth = 0
                            for back_idx in range(idx - 1, -1, -1):
                                bval = tokens[back_idx][1]
                                if bval == ")":
                                    depth += 1
                                elif bval == "(":
                                    depth -= 1
                                    if depth == 0:
                                        if looks_like_type_cast(tokens, back_idx, idx - 1):
                                            inner_cast = [tok[1] for tok in tokens[back_idx + 1:idx - 1]]
                                            if "*" not in inner_cast:
                                                casted_to_int = True
                                        break
                        if not casted_to_int:
                            op_str = tokens[idx + 1][1]
                            rhs_end = find_expr_end(tokens, idx + 2)
                            while rhs_end < total and tokens[rhs_end][1] in ("*", "/", "%"):
                                rhs_end = find_expr_end(tokens, rhs_end + 1)
                            rhs_expr = rewrite_tokens(tokens[idx + 2:rhs_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                            out.append("(G_U32(0x%08XU) %s (uint32_t)((int32_t)(%s) * %d))" % (va, op_str, rhs_expr, pelem_size))
                            idx = rhs_end
                            continue
                    out.append("G_U32(0x%08XU)" % va)
                    idx += 1
                    continue
                if idx + 1 < total and tokens[idx + 1][1] == "[":
                    rbrack = find_matching(tokens, idx + 1, "[", "]")
                    if rbrack != -1:
                        idx_expr = rewrite_tokens(tokens[idx + 2:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                        out.append("%s(0x%08XU + (uint32_t)((int32_t)(%s) * %d))" % (macro, va, idx_expr, elem_size))
                        idx = rbrack + 1
                        continue
                out.append("%s(0x%08XU)" % (macro, va))
                idx += 1
                continue

            vinfo = var_map.get(val)
            if vinfo is not None:
                if idx + 2 < total and tokens[idx + 1][1] == "." and re.match(r"^_\d+_\d+_$", tokens[idx + 2][1]):
                    slice_name = tokens[idx + 2][1]
                    var_ref = ("G_U32(%s)" % val) if vinfo["is_stack"] else val
                    if slice_name == "_0_3_" and idx + 3 < total and tokens[idx + 3][1] == "=":
                        semi_idx = idx + 4
                        while semi_idx < total and tokens[semi_idx][1] != ";":
                            semi_idx += 1
                        rhs_expr = rewrite_tokens(tokens[idx + 4:semi_idx], var_map, func_addr_map, globals_map, is_void, uses_stack)
                        out.append("(%s = ((%s & 0xFF000000U) | ((uint32_t)(%s) & 0xFFFFFFU)))" % (var_ref, var_ref, rhs_expr))
                        idx = semi_idx
                        continue
                    if slice_name == "_0_2_":
                        out.append("(*(uint16_t *)&(%s))" % var_ref)
                    elif slice_name == "_2_2_":
                        out.append("(((uint16_t *)&(%s))[1])" % var_ref)
                    elif slice_name == "_0_3_":
                        out.append("((uint32_t)(%s & 0xFFFFFFU))" % var_ref)
                    elif slice_name == "_1_3_":
                        out.append("((uint32_t)((%s >> 8) & 0xFFFFFFU))" % var_ref)
                    elif slice_name == "_3_1_":
                        out.append("(((uint8_t *)&(%s))[3])" % var_ref)
                    else:
                        out.append(var_ref)
                    idx += 3
                    continue

                if vinfo["is_stack"]:
                    if idx + 2 < total and tokens[idx + 1][1] == ".":
                        field_name = tokens[idx + 2][1]
                        if field_name == "palPalEntry" and (idx + 3 >= total or tokens[idx + 3][1] != "["):
                            if idx + 3 < total and tokens[idx + 3][1] in ("+", "-"):
                                op_str = tokens[idx + 3][1]
                                rhs_end = find_expr_end(tokens, idx + 4)
                                rhs_expr = rewrite_tokens(tokens[idx + 4:rhs_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                                out.append("((%s + 4U) %s (uint32_t)((int32_t)(%s) * 4))" % (val, op_str, rhs_expr))
                                idx = rhs_end
                                continue
                            out.append("(%s + 4U)" % val)
                            idx += 3
                            continue
                        out.append("(((%s *)hal_guest_to_host(%s))->%s)" % (vinfo["base_name"], val, field_name))
                        idx += 3
                        continue
                    if idx + 1 < total and tokens[idx + 1][1] == "[":
                        rbrack = find_matching(tokens, idx + 1, "[", "]")
                        if rbrack != -1:
                            idx_expr = rewrite_tokens(tokens[idx + 2:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                            if vinfo["is_ptr"] and vinfo["array_len"] > 0:
                                expr_str = "G_U32(%s + (uint32_t)((int32_t)(%s) * 4))" % (val, idx_expr)
                                idx = rbrack + 1
                                if idx < total and tokens[idx][1] == "[":
                                    rbrack2 = find_matching(tokens, idx, "[", "]")
                                    if rbrack2 != -1:
                                        idx2_expr = rewrite_tokens(tokens[idx + 1:rbrack2], var_map, func_addr_map, globals_map, is_void, uses_stack)
                                        macro = vinfo["elem_macro"] or "G_U32"
                                        expr_str = "%s(%s + (uint32_t)((int32_t)(%s) * %d))" % (macro, expr_str, idx2_expr, vinfo["elem_size"])
                                        idx = rbrack2 + 1
                                out.append(expr_str)
                                continue
                            if vinfo["is_ptr"] or (vinfo["array_len"] == 0 and vinfo["base_name"] not in STRUCT_TYPES):
                                macro = vinfo["elem_macro"] or "G_U32"
                                expr_str = "%s(G_U32(%s) + (uint32_t)((int32_t)(%s) * %d))" % (macro, val, idx_expr, vinfo["elem_size"])
                                idx = rbrack + 1
                                if idx < total and tokens[idx][1] == "[":
                                    rbrack2 = find_matching(tokens, idx, "[", "]")
                                    if rbrack2 != -1:
                                        idx2_expr = rewrite_tokens(tokens[idx + 1:rbrack2], var_map, func_addr_map, globals_map, is_void, uses_stack)
                                        expr_str = "G_U32(%s + (uint32_t)((int32_t)(%s) * 4))" % (expr_str, idx2_expr)
                                        idx = rbrack2 + 1
                                out.append(expr_str)
                                continue
                            if vinfo["base_name"] in STRUCT_TYPES:
                                if rbrack + 2 < total and tokens[rbrack + 1][1] == "." and tokens[rbrack + 2][1] == "palPalEntry" and (rbrack + 3 >= total or tokens[rbrack + 3][1] != "["):
                                    base_va_expr = "(%s + (uint32_t)((int32_t)(%s) * %d) + 4U)" % (val, idx_expr, vinfo["elem_size"])
                                    if rbrack + 3 < total and tokens[rbrack + 3][1] in ("+", "-"):
                                        op_str = tokens[rbrack + 3][1]
                                        rhs_end = find_expr_end(tokens, rbrack + 4)
                                        rhs_expr = rewrite_tokens(tokens[rbrack + 4:rhs_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                                        out.append("(%s %s (uint32_t)((int32_t)(%s) * 4))" % (base_va_expr, op_str, rhs_expr))
                                        idx = rhs_end
                                        continue
                                    out.append(base_va_expr)
                                    idx = rbrack + 3
                                    continue
                                out.append("(((%s *)hal_guest_to_host(%s))[(int32_t)(%s)])" % (vinfo["base_name"], val, idx_expr))
                            else:
                                macro = vinfo["elem_macro"] or "G_U8"
                                out.append("%s(%s + (uint32_t)((int32_t)(%s) * %d))" % (macro, val, idx_expr, vinfo["elem_size"]))
                            idx = rbrack + 1
                            continue
                    if vinfo["array_len"] == 0 and vinfo["base_name"] not in STRUCT_TYPES:
                        macro = "G_U32" if vinfo["is_ptr"] else (vinfo["elem_macro"] or "G_U32")
                        out.append("%s(%s)" % (macro, val))
                        idx += 1
                        continue
                    out.append(val)
                    idx += 1
                    continue

                if vinfo["is_ptr"]:
                    if idx + 2 < total and tokens[idx + 1][1] == "->":
                        field_name = tokens[idx + 2][1]
                        if field_name == "palPalEntry" and (idx + 3 >= total or tokens[idx + 3][1] != "["):
                            out.append("(%s + 4U)" % val)
                            idx += 3
                            continue
                        out.append("(((%s *)hal_guest_to_host(%s))->%s)" % (vinfo["base_name"], val, field_name))
                        idx += 3
                        continue
                    if idx + 1 < total and tokens[idx + 1][1] == "[":
                        rbrack = find_matching(tokens, idx + 1, "[", "]")
                        if rbrack != -1:
                            idx_expr = rewrite_tokens(tokens[idx + 2:rbrack], var_map, func_addr_map, globals_map, is_void, uses_stack)
                            if vinfo["base_name"] in STRUCT_TYPES and vinfo["stars"] == 1:
                                out.append("(((%s *)hal_guest_to_host(%s))[(int32_t)(%s)])" % (vinfo["base_name"], val, idx_expr))
                            else:
                                macro = vinfo["elem_macro"] or "G_U32"
                                out.append("%s(%s + (uint32_t)((int32_t)(%s) * %d))" % (macro, val, idx_expr, vinfo["elem_size"]))
                            idx = rbrack + 1
                            continue
                    if vinfo["elem_size"] > 1 and idx + 2 < total and tokens[idx + 1][1] in ("+", "-"):
                        casted_to_int = False
                        if idx > 0 and tokens[idx - 1][1] == ")":
                            depth = 0
                            for back_idx in range(idx - 1, -1, -1):
                                bval = tokens[back_idx][1]
                                if bval == ")":
                                    depth += 1
                                elif bval == "(":
                                    depth -= 1
                                    if depth == 0:
                                        if looks_like_type_cast(tokens, back_idx, idx - 1):
                                            inner_cast = [tok[1] for tok in tokens[back_idx + 1:idx - 1]]
                                            if "*" not in inner_cast:
                                                casted_to_int = True
                                        break
                        if not casted_to_int:
                            op_str = tokens[idx + 1][1]
                            rhs_end = find_expr_end(tokens, idx + 2)
                            while rhs_end < total and tokens[rhs_end][1] in ("*", "/", "%"):
                                rhs_end = find_expr_end(tokens, rhs_end + 1)
                            rhs_expr = rewrite_tokens(tokens[idx + 2:rhs_end], var_map, func_addr_map, globals_map, is_void, uses_stack)
                            out.append("(%s %s (uint32_t)((int32_t)(%s) * %d))" % (val, op_str, rhs_expr, vinfo["elem_size"]))
                            idx = rhs_end
                            continue
                    if vinfo["elem_size"] > 1 and idx + 1 < total and tokens[idx + 1][1] in ("++", "--"):
                        op_str = "+" if tokens[idx + 1][1] == "++" else "-"
                        out.append("(%s %s= %d)" % (val, op_str, vinfo["elem_size"]))
                        idx += 2
                        continue

            if idx + 2 < total and tokens[idx + 1][1] == "." and re.match(r"^_\d+_\d+_$", tokens[idx + 2][1]):
                slice_name = tokens[idx + 2][1]
                if slice_name == "_0_2_":
                    out.append("((uint16_t)(%s & 0xFFFFU))" % val)
                elif slice_name == "_2_2_":
                    out.append("((uint16_t)((%s >> 16) & 0xFFFFU))" % val)
                else:
                    out.append(val)
                idx += 3
                continue

        out.append(val)
        idx += 1

    return " ".join(out)


def lift_function(func_va, func_name, raw_func, func_addr_map, globals_map, direct_called_funcs):
    sig_str, body_str = split_signature_and_body(raw_func)
    if sig_str is None:
        return None
    ret_c_type, params, is_void = parse_signature(sig_str, func_name)
    locals_list, stmt_text = parse_locals_and_stmts(body_str)

    raw_tokens = tokenize_c(stmt_text)
    addr_taken = set()
    for idx in range(len(raw_tokens) - 1):
        if raw_tokens[idx][1] == "&" and is_unary_context(raw_tokens, idx) and raw_tokens[idx + 1][0] == "ident":
            if idx + 2 < len(raw_tokens) and raw_tokens[idx + 2][1] == "->":
                continue
            addr_taken.add(raw_tokens[idx + 1][1])

    in_stack_re = re.compile(r"^in_stack_([0-9a-fA-F]{8})$")
    promoted_names = set()
    if len(params) == 0 and func_name not in direct_called_funcs:
        found_stack_params = sorted(set(
            int(in_stack_re.match(val).group(1), 16)
            for kind, val in raw_tokens
            if kind == "ident" and in_stack_re.match(val) and 4 <= int(in_stack_re.match(val).group(1), 16) <= 32
        ))
        if found_stack_params:
            local_by_name = {linfo["name"]: linfo for linfo in locals_list}
            max_off = max(found_stack_params)
            for off in range(4, max_off + 1, 4):
                pname = "in_stack_%08x" % off
                promoted_names.add(pname)
                orig = local_by_name.get(pname)
                params.append({
                    "name": pname,
                    "c_type": "uint32_t",
                    "is_ptr": orig["is_ptr"] if orig else False,
                    "stars": orig["stars"] if orig else 0,
                    "elem_size": orig["elem_size"] if orig else 4,
                    "elem_macro": orig["elem_macro"] if orig else "G_U32",
                    "base_name": orig["base_name"] if orig else "uint",
                    "is_stack": False,
                    "array_len": 0,
                })
            locals_list = [linfo for linfo in locals_list if linfo["name"] not in promoted_names]

    stack_off_re = re.compile(r"^(?:local|[a-zA-Z]+Stack)_([0-9a-fA-F]+)$")
    frame_offsets = {}
    for linfo in locals_list:
        m_off = stack_off_re.match(linfo["name"])
        if m_off:
            frame_offsets[linfo["name"]] = int(m_off.group(1), 16)

    var_map = {}
    for pinfo in params:
        var_map[pinfo["name"]] = pinfo
    for linfo in locals_list:
        if linfo["name"] in addr_taken:
            linfo["is_stack"] = True
        var_map[linfo["name"]] = linfo

    uses_stack = any(linfo["is_stack"] for linfo in locals_list)
    if uses_stack:
        for linfo in locals_list:
            if not linfo["is_ptr"] and linfo["name"] in frame_offsets:
                linfo["is_stack"] = True

    extra_inits = set()
    for kind, val in raw_tokens:
        if kind == "ident" and val not in var_map:
            if val.startswith(("extraout_", "unaff_", "in_EAX", "in_ECX", "in_EDX", "in_EBX", "in_ESI", "in_EDI", "in_stack_", "uStack", "iStack", "puStack", "pcStack", "in_FS_OFFSET", "in_CF", "in_ZF", "in_SF", "in_OF", "bRam", "uRam", "iRam", "register0x", "_param_")):
                extra_inits.add(val)

    param_decl_str = ", ".join("uint32_t %s" % pinfo["name"] for pinfo in params) if params else "void"
    header = "%s %s(%s)" % (ret_c_type, func_name, param_decl_str)

    decl_out = []
    if uses_stack:
        decl_out.append("    uint32_t _hal_sp_save = hal_stack_save();")
        max_frame_off = max(frame_offsets.values()) if frame_offsets else 0
        if max_frame_off > 0:
            frame_bytes = max_frame_off + 320
            decl_out.append("    uint32_t _hal_frame = hal_stack_alloc(%dU);" % frame_bytes)
    for linfo in locals_list:
        if linfo["is_stack"]:
            if linfo["name"] in frame_offsets:
                rel_off = 64 + max_frame_off - frame_offsets[linfo["name"]]
                decl_out.append("    uint32_t %s = _hal_frame + %dU;" % (linfo["name"], rel_off))
            else:
                if linfo["array_len"] > 0:
                    if linfo["base_name"] in STRUCT_TYPES:
                        byte_expr = "sizeof(%s) * %d" % (linfo["base_name"], linfo["array_len"])
                    else:
                        byte_expr = "%d" % (linfo["elem_size"] * linfo["array_len"])
                elif linfo["base_name"] in STRUCT_TYPES:
                    byte_expr = "sizeof(%s)" % linfo["base_name"]
                else:
                    byte_expr = "%d" % max(4, linfo["elem_size"])
                decl_out.append("    uint32_t %s = hal_stack_alloc((uint32_t)(%s));" % (linfo["name"], byte_expr))
        else:
            decl_out.append("    %s %s = 0;" % (linfo["c_type"], linfo["name"]))
    for ename in sorted(extra_inits):
        decl_out.append("    uint32_t %s = 0;" % ename)

    rewritten_body = rewrite_tokens(raw_tokens, var_map, func_addr_map, globals_map, is_void, uses_stack)
    if func_name == "FUN_00411949":
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(( arg_1 + 0x1c ))))",
            "rr32_call_indirect_1((uint32_t)(G_U32(( arg_1 + 0x1c ))), (uint32_t)(arg_1 + 10U))"
        )
    elif func_name == "FUN_00411fc2":
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(( arg_1 + 0x32 ))))",
            "rr32_call_indirect_1((uint32_t)(G_U32(( arg_1 + 0x32 ))), (uint32_t)(arg_1))"
        )
    elif func_name == "FUN_004256d0":
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(G_U32(( 0x00442540U + G_S16(0x0044253EU) * 4 ))))) ;",
            "rr32_call_indirect_0((uint32_t)(G_U32(G_U32(( 0x00442540U + G_S16(0x0044253EU) * 4 ))))) ; G_U32(0x0044020CU) = 0U ;"
        )
    elif func_name == "MainWndProc":
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(0x00440444U)))",
            "rr32_call_indirect_2((uint32_t)(G_U32(0x00440444U)), (uint32_t)G_U32(0x004447A4U), (uint32_t)G_U32(0x004447A8U))"
        )
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(0x00440448U)))",
            "rr32_call_indirect_2((uint32_t)(G_U32(0x00440448U)), (uint32_t)G_U32(0x004447A4U), (uint32_t)G_U32(0x004447A8U))"
        )
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(0x0044044CU)))",
            "rr32_call_indirect_2((uint32_t)(G_U32(0x0044044CU)), (uint32_t)G_U32(0x004447B4U), (uint32_t)G_S16(0x004447BAU))"
        )
    elif func_name == "FUN_0041146d":
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_0((uint32_t)(G_U32(0x004401F0U)))",
            "rr32_call_indirect_2((uint32_t)(G_U32(0x004401F0U)), (uint32_t)in_stack_00000004, (uint32_t)in_stack_00000008)"
        )
    elif func_name == "FUN_004140b8":
        rewritten_body = rewritten_body.replace(
            "rr32_call_indirect_4((uint32_t)(G_U32(( arg_1_00 + 0x12 ))), (uint32_t)(uVar5), (uint32_t)(uVar6), (uint32_t)(arg_3), (uint32_t)(arg_1_00))",
            "rr32_call_indirect_1((uint32_t)(G_U32(( arg_1_00 + 0x12 ))), (uint32_t)(arg_1_00))"
        )
    epilogue = ""
    if uses_stack and is_void:
        epilogue = "\n    hal_stack_restore(_hal_sp_save);"
    elif not is_void:
        if uses_stack:
            epilogue = "\n    hal_stack_restore(_hal_sp_save);\n    return 0;"
        else:
            epilogue = "\n    return 0;"

    full_def = "%s {\n%s\n    %s%s\n}\n" % (header, "\n".join(decl_out), rewritten_body, epilogue)
    return {
        "va": func_va,
        "name": func_name,
        "header": header,
        "param_count": len(params),
        "is_void": is_void,
        "code": full_def,
    }


def emit_indirect_dispatchers(lifted_funcs):
    lines = []
    wing_cases_0 = [
        "        case 0x00490001U: return hal_win32_wing_create_dc();",
    ]
    wing_cases_1 = [
        "        case 0x00490002U: return 1U;",
    ]
    wing_cases_3 = [
        "        case 0x00490003U: return hal_win32_wing_create_bitmap(arg1, arg2, arg3);",
    ]
    wing_cases_4 = [
        "        case 0x00490006U: return hal_win32_wing_set_dib_color_table(arg1, arg2, arg3, arg4);",
    ]
    wing_cases_8 = [
        "        case 0x0049000AU: return hal_win32_wing_bitblt(arg1, (int32_t)arg2, (int32_t)arg3, (int32_t)arg4, (int32_t)arg5, arg6, (int32_t)arg7, (int32_t)arg8);",
    ]
    wing_map = {
        0: wing_cases_0,
        1: wing_cases_1,
        3: wing_cases_3,
        4: wing_cases_4,
        8: wing_cases_8,
    }
    for argc in (0, 1, 2, 3, 4, 5, 6, 8):
        if argc == 0:
            sig = "uint32_t rr32_call_indirect_0(uint32_t fn_va)"
        else:
            arg_decls = ", ".join("uint32_t arg%d" % (ii + 1) for ii in range(argc))
            sig = "uint32_t rr32_call_indirect_%d(uint32_t fn_va, %s)" % (argc, arg_decls)
        lines.append(sig + " {")
        lines.append("    switch (fn_va) {")
        for extra_case in wing_map.get(argc, []):
            lines.append(extra_case)
        for fn in lifted_funcs:
            pcount = fn["param_count"]
            if pcount == argc or (argc == 0 and pcount > 0):
                call_args_list = []
                for ii in range(pcount):
                    if ii < argc:
                        call_args_list.append("arg%d" % (ii + 1))
                    else:
                        call_args_list.append("0U")
                call_args = ", ".join(call_args_list)
                if fn["is_void"]:
                    lines.append("        case 0x%08XU: %s(%s); return 0;" % (fn["va"], fn["name"], call_args))
                else:
                    lines.append("        case 0x%08XU: return %s(%s);" % (fn["va"], fn["name"], call_args))
        if argc == 1:
            lines.append("        default: return rr32_call_indirect_0(fn_va);")
        elif argc == 2:
            lines.append("        default: return rr32_call_indirect_1(fn_va, arg1);")
        elif argc == 3:
            lines.append("        default: return rr32_call_indirect_2(fn_va, arg1, arg2);")
        elif argc == 4:
            lines.append("        default: return rr32_call_indirect_3(fn_va, arg1, arg2, arg3);")
        elif argc == 5:
            lines.append("        default: return rr32_call_indirect_4(fn_va, arg1, arg2, arg3, arg4);")
        elif argc == 6:
            lines.append("        default: return rr32_call_indirect_5(fn_va, arg1, arg2, arg3, arg4, arg5);")
        elif argc == 8:
            lines.append("        default: return rr32_call_indirect_6(fn_va, arg1, arg2, arg3, arg4, arg5, arg6);")
        else:
            lines.append("        default: return 0;")
        lines.append("    }")
        lines.append("}")
        lines.append("")
    return "\n".join(lines)


SKIP_BRIDGE_FUNCS = {
    "FUN_00414c95",
    "FUN_00415581",
    "FUN_00416518",
    "FUN_00417550",
    "FUN_004175a6",
    "FUN_00417619",
    "FUN_004176b2",
    "FUN_004176f6",
    "FUN_00417739",
    "FUN_0041780b",
    "FUN_0041785e",
    "FUN_00417ea8",
    "FUN_00417f00",
}


def main():
    decomp_dir = os.path.join("work", "decomp")
    out_dir = os.path.join("native", "rr1_core")
    lifted_path = os.path.join(decomp_dir, "rr32_lifted.c")
    symbols_path = os.path.join(decomp_dir, "rr32_symbols.json")
    globals_path = os.path.join(decomp_dir, "rr32_globals.json")
    data_bin_path = os.path.join(decomp_dir, "rr32_data.bin")

    emit_data_c(data_bin_path, os.path.join(out_dir, "rr32_data.c"))

    with open(symbols_path, "r", encoding="utf-8") as sym_file:
        symbols = json.load(sym_file)
    with open(globals_path, "r", encoding="utf-8") as glob_file:
        globals_list = json.load(glob_file)

    globals_map = {}
    for entry in globals_list:
        globals_map[entry["offset"]] = entry

    with open(lifted_path, "r", encoding="utf-8") as scan_file:
        scan_text = scan_file.read()
    for m_sp in re.finditer(r"\bsVar\d+\s*=\s*\*DAT_([0-9a-fA-F]{8})\b", scan_text):
        g_va = int(m_sp.group(1), 16)
        globals_map[g_va] = {"offset": g_va, "size": 4, "type": "short *"}
    for m_up in re.finditer(r"\b\*DAT_([0-9a-fA-F]{8})\s*=", scan_text):
        g_va = int(m_up.group(1), 16)
        if g_va not in globals_map:
            globals_map[g_va] = {"offset": g_va, "size": 4, "type": "undefined4 *"}

    func_addr_map = {}
    for entry in symbols:
        if not entry["is_external"] and not entry["is_thunk"] and entry["offset"] < GAME_CODE_LIMIT:
            func_addr_map[entry["name"]] = entry["offset"]

    raw_funcs = parse_functions(lifted_path)
    game_funcs = [item for item in raw_funcs if 0x00410074 <= item[0] < GAME_CODE_LIMIT]
    total_funcs = len(game_funcs)

    direct_called_funcs = set()
    for _, fname_iter, raw_body in game_funcs:
        for m_call in re.finditer(r"\b(FUN_[0-9a-fA-F]{8})\s*\(", raw_body):
            called_name = m_call.group(1)
            if called_name != fname_iter:
                direct_called_funcs.add(called_name)

    lifted_funcs = []
    for idx, (func_va, func_name, raw_code) in enumerate(game_funcs):
        if (idx + 1) % 100 == 0 or (idx + 1) == total_funcs:
            print("Lifting functions: %d/%d" % (idx + 1, total_funcs))
        if func_name in SKIP_BRIDGE_FUNCS:
            continue
        res = lift_function(func_va, func_name, raw_code, func_addr_map, globals_map, direct_called_funcs)
        if res is not None:
            lifted_funcs.append(res)

    out_lines = [
        '#include "hal_win32_bridge.h"',
        '#include "hal_gr_bridge.h"',
        '',
        'void rr32_load_initial_data(void);',
        '',
    ]
    for fn in lifted_funcs:
        out_lines.append(fn["header"] + ";")
    out_lines.append("")

    for fn in lifted_funcs:
        out_lines.append(fn["code"])

    out_lines.append(emit_indirect_dispatchers(lifted_funcs))

    out_lines.append("int rr32_init(void) {")
    out_lines.append("    rr32_load_initial_data();")
    out_lines.append("    G_U32(0x004447ACU) = 1U;")
    out_lines.append("    G_U32(0x0044479CU) = 0x00400000U;")
    out_lines.append("    G_S32(0x00444778U) = 0;")
    out_lines.append("    G_S32(0x0044477CU) = 0;")
    out_lines.append("    G_S32(0x00444780U) = HAL_SCREEN_WIDTH;")
    out_lines.append("    G_S32(0x00444784U) = HAL_SCREEN_HEIGHT;")
    out_lines.append("    uint32_t win_ok = FUN_00414a8e(1U);")
    out_lines.append("    if ((int16_t)win_ok == 0) { return 0; }")
    out_lines.append("    uint32_t init_ok = FUN_004127b7();")
    out_lines.append("    if ((int16_t)init_ok == 0) { return 0; }")
    out_lines.append("    G_U16(0x004447A0U) = 1U;")
    out_lines.append("    FUN_004128d2();")
    out_lines.append("    return 1;")
    out_lines.append("}")
    out_lines.append("")
    out_lines.append("void rr32_tick_once(void) {")
    out_lines.append("    uint32_t sp_save = hal_stack_save();")
    out_lines.append("    uint32_t msg_va = hal_stack_alloc((uint32_t)sizeof(tagMSG));")
    out_lines.append("    while (PeekMessageA(msg_va, 0U, 0U, 0U, 1U) != 0U) {")
    out_lines.append("        TranslateMessage(msg_va);")
    out_lines.append("        DispatchMessageA(msg_va);")
    out_lines.append("    }")
    out_lines.append("    hal_stack_restore(sp_save);")
    out_lines.append("    FUN_004256d0();")
    out_lines.append("    uint32_t surf_ptr = G_U32(0x00444846U);")
    out_lines.append("    int16_t surf_w = G_S16(0x0044483EU);")
    out_lines.append("    int16_t surf_h = G_S16(0x00444840U);")
    out_lines.append("    int16_t surf_stride = G_S16(0x00444842U);")
    out_lines.append("    if (surf_ptr != 0U && surf_w > 0 && surf_h > 0 && surf_stride > 0) {")
    out_lines.append("        hal_present_from_guest(surf_ptr, (int32_t)surf_w, (int32_t)surf_h, (int32_t)surf_stride);")
    out_lines.append("    }")
    out_lines.append("}")
    out_lines.append("")

    out_game_c = os.path.join(out_dir, "rr32_game.c")
    with open(out_game_c, "w", encoding="utf-8") as out_file:
        out_file.write("\n".join(out_lines))
    print("Generated %s (%d functions)" % (out_game_c, len(lifted_funcs)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
