import type { Category, SavingsGoal, ThemeID } from './types';

export const THEMES: ThemeID[] = ['blush', 'neonSyndicate'];

export const themeLabel: Record<ThemeID, { name: string; tagline: string }> = {
  blush: { name: 'Blush', tagline: 'Soft, playful, pink' },
  neonSyndicate: { name: 'Neon Syndicate', tagline: 'Black, gold, neon' },
};

export function copy(theme: ThemeID, blush: string, neon: string): string {
  return theme === 'neonSyndicate' ? neon : blush;
}

export function categoryName(category: Category | undefined, theme: ThemeID): string {
  if (!category) return 'Category';
  if (theme === 'neonSyndicate') return category.name;
  const id = category.id.toLowerCase();
  const name = category.name.toLowerCase();
  if (id.includes('grocer') || name === 'groceries') return 'Grocery Haul';
  if (id.includes('rent') || name === 'rent') return 'Rent, Bestie';
  if (id.includes('transport') || name === 'transport') return 'Vroom Vroom';
  if (id.includes('dining') || name === 'dining') return 'Treat Yourself';
  if (id.includes('utilities') || name === 'utilities') return 'Adulting Bills';
  if (id.includes('salary') || name === 'salary') return 'Payday Princess';
  if (id.includes('freelance') || name === 'freelance') return 'Side Hustle';
  if (id.includes('shopping') || name === 'shopping') return 'Retail Therapy';
  return category.name;
}

export function categoryEmoji(category: Category | undefined): string {
  if (!category) return '🏷️';
  if (category.emoji) return category.emoji;
  const id = category.id.toLowerCase();
  const name = category.name.toLowerCase();
  if (id.includes('grocer') || name.includes('grocer')) return '🛒';
  if (id.includes('rent') || name.includes('rent')) return '🏠';
  if (id.includes('transport') || name.includes('transport')) return '🚗';
  if (id.includes('dining') || name.includes('dining')) return '🍰';
  if (id.includes('utilities') || name.includes('utilities')) return '💡';
  if (id.includes('shopping') || name.includes('shopping')) return '🛍️';
  if (id.includes('salary') || name.includes('salary')) return '💰';
  if (id.includes('freelance') || name.includes('freelance')) return '💻';
  return '🏷️';
}

export function goalEmoji(goal: SavingsGoal): string {
  if (goal.emoji) return goal.emoji;
  const lower = goal.name.toLowerCase();
  if (/(emergency|safety)/.test(lower)) return '🛟';
  if (/(trip|vacation|travel)/.test(lower)) return '🌴';
  if (/(house|home)/.test(lower)) return '🏡';
  if (/wedding/.test(lower)) return '💍';
  if (/car/.test(lower)) return '🚗';
  if (/(educat|school)/.test(lower)) return '🎓';
  return '🎯';
}

export function themeBackground(theme: ThemeID): string {
  const base = import.meta.env.BASE_URL;
  return theme === 'neonSyndicate' ? `${base}textures/neon.jpg` : `${base}textures/blush.jpg`;
}

export function memberInitials(name: string): string {
  return name.trim().slice(0, 1).toUpperCase() || 'M';
}
