import re, json
import sys, os
src = open(sys.argv[1] if len(sys.argv) > 1 else 'globalTypes.d.luau').read().split('\n')
meta = json.loads(src[0][len('--#METADATA#'):])
classes = {}
enums = {}
i = 0
cls_re = re.compile(r'^declare extern type (\w+)(?: extends (\w+))? with')
while i < len(src):
    m = cls_re.match(src[i])
    if m:
        name, sup = m.group(1), m.group(2)
        props, methods = {}, {}
        if src[i].endswith(' with end'):
            classes[name] = {'super': sup, 'props': props, 'methods': methods}
            i += 1
            continue
        i += 1
        while i < len(src) and src[i] != 'end':
            line = src[i].strip()
            fm = re.match(r'^function (\w+)\(', line)
            pm = re.match(r'^(\w+): (.+)$', line)
            if fm:
                methods[fm.group(1)] = True
            elif pm:
                props[pm.group(1)] = pm.group(2).strip()
            i += 1
        if name.startswith('Enum') and name.endswith('_INTERNAL'):
            enums[name[4:-9]] = [k for k in props]
        else:
            classes[name] = {'super': sup, 'props': props, 'methods': methods}
    i += 1
def lua(v, ind=''):
    if isinstance(v, dict):
        parts = []
        for k, val in v.items():
            key = k if re.match(r'^[A-Za-z_]\w*$', k) else '[%s]' % json.dumps(k)
            parts.append('%s=%s' % (key, lua(val)))
        return '{' + ','.join(parts) + '}'
    if isinstance(v, list):
        return '{' + ','.join(lua(x) for x in v) + '}'
    if v is True: return 'true'
    if v is None: return 'nil'
    return json.dumps(v)
out = 'return ' + lua({'Classes': classes, 'Enums': enums, 'Creatable': meta['CREATABLE_INSTANCES'], 'Services': meta['SERVICES']})
open('api.luau','w').write(out)
print(len(classes), 'classes', len(enums), 'enums', len(out)//1024, 'KB')
