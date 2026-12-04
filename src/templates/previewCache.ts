import type { DocumentProject, TemplateDefinition } from '../core/types';
import { createProjectFromTemplate } from './index';

const cache = new Map<string, DocumentProject>();

/** Lazily build and memoize builtin template preview projects so Home filtering never rebuilds them. */
export function getTemplatePreviewProject(tpl: TemplateDefinition): DocumentProject {
  if (tpl.userProject) return tpl.userProject;
  const cached = cache.get(tpl.id);
  if (cached) return cached;
  const project = createProjectFromTemplate(tpl, { mode: 'editable', includeReferenceScan: false });
  cache.set(tpl.id, project);
  return project;
}
