export function buildForest(rows) {
    const nodes = new Map(rows.map(row => [row.id, { ...row, name: row.id, label: row.label, items: [] }]));
    const parents = new Map(rows.filter(row => nodes.has(row.manager)).map(row => [row.id, row.manager]));
    const done = new Set();
    for (const id of nodes.keys()) {
        const path = new Set();
        let current = id;
        while (parents.has(current) && !done.has(current)) {
            if (path.has(current)) {
                parents.delete(current);
                break;
            }
            path.add(current);
            current = parents.get(current);
        }
        for (const seen of path) done.add(seen);
    }
    const roots = [];
    for (const [id, node] of nodes) {
        const parent = nodes.get(parents.get(id));
        (parent ? parent.items : roots).push(node);
    }
    return roots;
}