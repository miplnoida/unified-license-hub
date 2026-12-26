/* eslint-disable react-refresh/only-export-components -- helpers are kept beside the screen that owns them; this rule concerns live reload while developing only */
import { useEffect, useRef } from 'react';
import { CKEditor } from '@ckeditor/ckeditor5-react';
import {
  Alignment, AutoLink, Bold, ClassicEditor, Essentials, FontBackgroundColor, FontColor, FontFamily, FontSize,
  Fullscreen, Heading, Italic, Link, List, Paragraph, PasteFromOffice, RemoveFormat, Strikethrough, Table,
  TableCellProperties, TableColumnResize, TableProperties, TableToolbar, Underline,
  type EditorConfig,
} from 'ckeditor5';
import 'ckeditor5/ckeditor5.css';
import type { PolicyEditorProps } from '@/components/content/PolicyBasicEditor';
import { cn } from '@/lib/utils';

/** Toolbar and features for the managed pages. Headings keep the levels already stored (h2-h4). */
export function policyCkEditorConfig(licenseKey: string): EditorConfig {
  return {
    licenseKey,
    plugins: [
      Essentials, Paragraph, Heading, Bold, Italic, Underline, Strikethrough,
      FontSize, FontFamily, FontColor, FontBackgroundColor, Alignment, List, Link, AutoLink,
      Table, TableToolbar, TableProperties, TableCellProperties, TableColumnResize,
      RemoveFormat, PasteFromOffice, Fullscreen,
    ],
    toolbar: {
      items: [
        'undo', 'redo', '|', 'heading', '|', 'fontSize', 'fontFamily', 'fontColor', 'fontBackgroundColor', '|',
        'bold', 'italic', 'underline', 'strikethrough', 'removeFormat', '|',
        'alignment', 'bulletedList', 'numberedList', '|', 'link', 'insertTable', '|', 'fullscreen',
      ],
      shouldNotGroupWhenFull: true,
    },
    heading: {
      options: [
        { model: 'paragraph', title: 'Paragraph', class: 'ck-heading_paragraph' },
        { model: 'heading1', view: 'h2', title: 'Heading 1', class: 'ck-heading_heading1' },
        { model: 'heading2', view: 'h3', title: 'Heading 2', class: 'ck-heading_heading2' },
        { model: 'heading3', view: 'h4', title: 'Heading 3', class: 'ck-heading_heading3' },
      ],
    },
    // Sizes are saved as plain sizes so the public page shows exactly what was chosen.
    fontSize: { options: [12, 14, 'default', 18, 20, 24], supportAllValues: true },
    fontFamily: { supportAllValues: true },
    link: { defaultProtocol: 'https://', addTargetToExternalLinks: true },
    table: {
      contentToolbar: ['tableColumn', 'tableRow', 'mergeTableCells', 'tableProperties', 'tableCellProperties'],
    },
    placeholder: 'Write the page content here',
  };
}

/** CKEditor 5 for the managed public pages, using the configured GPL or commercial licence. */
export default function PolicyCkEditor({ value, onChange, disabled, invalid, describedBy, licenseKey }: PolicyEditorProps & { licenseKey: string }) {
  const editorRef = useRef<ClassicEditor | null>(null);
  const lastEmitted = useRef(value);

  // Load content that arrives after the editor was created (or a reset).
  useEffect(() => {
    const editor = editorRef.current;
    if (editor && value !== lastEmitted.current && value !== editor.getData()) {
      lastEmitted.current = value;
      editor.setData(value || '');
    }
  }, [value]);

  return (
    <div
      className={cn('policy-ckeditor rounded-md', invalid && 'ring-1 ring-destructive', disabled && 'opacity-70')}
      aria-invalid={invalid || undefined}
      aria-describedby={describedBy}
    >
      <CKEditor
        editor={ClassicEditor}
        config={policyCkEditorConfig(licenseKey)}
        data={value}
        disabled={disabled}
        onReady={(editor) => {
          editorRef.current = editor;
          // The same look as the preview and the public page.
          editor.editing.view.change((writer) => {
            const root = editor.editing.view.document.getRoot();
            if (root) {
              writer.addClass('policy-content', root);
              writer.setAttribute('aria-label', 'Content', root);
            }
          });
        }}
        onChange={(_event, editor) => {
          const html = editor.getData();
          lastEmitted.current = html;
          onChange(html);
        }}
      />
    </div>
  );
}
