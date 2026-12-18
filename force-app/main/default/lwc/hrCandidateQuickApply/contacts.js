export function contacts(text) {
    const lines = String(text || '').split(/\r?\n/).map(line => line.trim()).filter(Boolean);
    const content = lines.join('\n');
    const email = content.match(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/i)?.[0] || '';
    const phone = content.match(/(?:^|[^\w])((?:\+\d{1,3}[ .-]?)?(?:\(\d{2,4}\)|\d{2,4})[ .-]?\d{3,4}[ .-]?\d{3,4})(?!\d)/m)?.[1] || '';
    const profile = content.match(/(?:https?:\/\/)?(?:[\w-]+\.)?linkedin\.com\/in\/[\w%/-]+/i)?.[0] || '';
    const name = lines.map(line => line.replace(/^(?:nombre(?: completo)?|name)\s*:\s*/i, ''))
        .find(line => !/^(?:curr[ií]cul[ou]m?|hoja de vida|curr[ií]culo|resume|experiencia|perfil profesional|contacto|datos personales)\b/i.test(line) && /^[\p{L}][\p{L}'’.-]*(?:\s+[\p{L}][\p{L}'’.-]*){1,6}$/u.test(line)) || '';
    return { name, email, phone, linkedin: profile ? 'https://' + profile.replace(/^https?:\/\//i, '') : '' };
}