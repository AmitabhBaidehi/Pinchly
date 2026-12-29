'use client';

import { useState } from 'react';
import {
  Bookmark,
  Compass,
  Cpu,
  GraduationCap,
  Utensils,
  Zap,
} from 'lucide-react';
import styles from './NoteThumb.module.css';

interface NoteThumbProps {
  src?: string | null;
  category: string;
  alt?: string;
  className?: string;
}

export function getCategoryVisual(category: string) {
  const c = category.toLowerCase();
  if (c === 'recipe') {
    return { Icon: Utensils, gradient: styles.gradRecipe };
  }
  if (c === 'travel' || c === 'trip') {
    return { Icon: Compass, gradient: styles.gradTrip };
  }
  if (c === 'directory' || c.includes('tech') || c.includes('tool')) {
    return { Icon: Cpu, gradient: styles.gradTech };
  }
  if (c === 'productivity') {
    return { Icon: Zap, gradient: styles.gradProd };
  }
  if (c === 'tutorial' || c === 'educational') {
    return { Icon: GraduationCap, gradient: styles.gradTrip };
  }
  return { Icon: Bookmark, gradient: styles.gradDefault };
}

export function NoteThumb({ src, category, alt = '', className = '' }: NoteThumbProps) {
  const [failed, setFailed] = useState(false);
  const { Icon, gradient } = getCategoryVisual(category);
  const showImage = Boolean(src && src.trim() && !failed);

  if (showImage) {
    return (
      // eslint-disable-next-line @next/next/no-img-element
      <img
        src={src!}
        alt={alt}
        className={`${styles.img} ${className}`}
        loading="lazy"
        onError={() => setFailed(true)}
      />
    );
  }

  return (
    <div className={`${styles.fallback} ${gradient} ${className}`} aria-hidden="true">
      <Icon size={24} strokeWidth={1.75} />
    </div>
  );
}
