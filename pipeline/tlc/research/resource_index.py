import re

from pipeline.tlc.research import decomp_source


class ResourceIndex:
    def __init__(self, resources, search_order=None):
        self.search_order = search_order
        self.by_type = {}
        self.by_id = {}
        for type_name, entries in resources.items():
            for key in entries:
                container, resource_id = key.split(":")
                number = int(resource_id)
                self.by_type.setdefault(type_name, {}).setdefault(number, []).append(container)
                self.by_id.setdefault(number, []).append((type_name, container))
        for containers in self.by_type.values():
            for number in containers:
                containers[number].sort()
        for number in self.by_id:
            self.by_id[number].sort()

    def ids(self):
        return sorted(self.by_id)

    def describe(self, type_name, number):
        containers = self.by_type.get(type_name, {}).get(number)
        if not containers:
            return f"{type_name} {number} (not in pack)"
        if self.search_order is not None and len(containers) > 1:
            return self._resolved(containers, number)
        return " / ".join(f"{container}:{number}" for container in containers)

    def describe_any(self, number):
        if self.search_order is None:
            return ", ".join(f"{type_name} {container}:{number}" for type_name, container in self.by_id.get(number, []))
        parts = []
        for type_name in sorted({type_name for type_name, _container in self.by_id.get(number, [])}):
            parts.append(f"{type_name} {self.describe(type_name, number)}")
        return ", ".join(parts)

    def resolve(self, type_name, number):
        containers = self.by_type.get(type_name, {}).get(number)
        if not containers:
            return None
        if self.search_order is None:
            return containers[0]
        return min(containers, key=self.search_order.index)

    def _resolved(self, containers, number):
        ordered = sorted(containers, key=self.search_order.index)
        shadowed = ", ".join(f"{container}:{number}" for container in ordered[1:])
        return f"{ordered[0]}:{number} (resolves here; shadows {shadowed})"


def lookup_shape(layout):
    return {
        "count": getattr(layout, "RESOURCE_LOOKUP_ARGUMENT_COUNT", 2),
        "type": getattr(layout, "RESOURCE_LOOKUP_TYPE_ARGUMENT", 1),
        "id": getattr(layout, "RESOURCE_LOOKUP_ID_ARGUMENT", 0),
        "identity_addresses": getattr(layout, "RESOURCE_IDENTITY_WRAPPER_VAS", ()),
    }


def find_loaders(source, image, layout):
    shape = lookup_shape(layout)
    identity_names = [source.name_at(address) for address in shape["identity_addresses"]]
    lookup_name = source.name_at(layout.RESOURCE_LOOKUP_VA)
    loaders = {}
    for function in source.functions:
        for call in decomp_source.find_calls(function, lookup_name):
            if len(call["arguments"]) != shape["count"]:
                continue
            type_name = _type_string(image, decomp_source.global_address(call["arguments"][shape["type"]]))
            argument_index = _parameter_index(function, call["arguments"][shape["id"]], identity_names)
            if type_name is not None and argument_index is not None:
                loaders[function.name] = (type_name, argument_index)
    changed = True
    while changed:
        changed = False
        for function in source.functions:
            if function.name in loaders:
                continue
            for loader_name in list(loaders):
                type_name, loader_index = loaders[loader_name]
                for call in decomp_source.find_calls(function, loader_name):
                    if loader_index >= len(call["arguments"]):
                        continue
                    argument_index = _parameter_index(function, call["arguments"][loader_index], identity_names)
                    if argument_index is not None and function.name not in loaders:
                        loaders[function.name] = (type_name, argument_index)
                        changed = True
    return loaders


def _type_string(image, address):
    if address is None:
        return None
    try:
        text = image.read_c_string(address, 8)
    except (ValueError, IndexError):
        return None
    if len(text) == 0 or len(text) > 4 or not text.replace(b"_", b"A").isalpha() or not text.isupper():
        return None
    return text.decode("ascii")


def _parameter_index(function, text, identity_names=()):
    value = decomp_source.unwrap_argument(text)
    if identity_names:
        value = _through_identity(function, value, identity_names)
    if not value.startswith("arg_") or not value[4:].isdigit():
        return None
    if value not in decomp_source.parameter_names(function):
        return None
    return int(value[4:]) - 1


def _through_identity(function, value, identity_names):
    for identity_name in identity_names:
        inline = identity_name + "("
        if value.startswith(inline) and value.endswith(")"):
            return decomp_source.unwrap_argument(value[len(inline) : -1])
    if not re.fullmatch(r"\w+", value) or value in decomp_source.parameter_names(function):
        return value
    for identity_name in identity_names:
        assignment = re.search(rf"\b{value}\s*=\s*{re.escape(identity_name)}\((.*?)\);", function.text())
        if assignment is not None:
            return decomp_source.unwrap_argument(assignment.group(1))
    return value


def resource_loads(function, loaders):
    loads = []
    for loader_name, (type_name, argument_index) in loaders.items():
        for call in decomp_source.find_calls(function, loader_name):
            if argument_index >= len(call["arguments"]):
                continue
            number = decomp_source.constant_argument(call["arguments"][argument_index])
            if number is None or number <= 0:
                continue
            loads.append({"type": type_name, "id": number, "line": call["line"], "loader": loader_name})
    loads.sort(key=lambda load: load["line"])
    return loads
