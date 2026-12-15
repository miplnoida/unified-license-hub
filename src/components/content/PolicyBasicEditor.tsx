import { useEffect, useState } from 'react';
import { EditorContent, useEditor } from '@tiptap/react';
import StarterKit from '@tiptap/starter-kit';
import Underline from '@tiptap/extension-underline';
import Link from '@tiptap/extension-link';
import Table from '@tiptap/extension-table';
import TableRow from '@tiptap/extension-table-row';
import TableCell from '@tiptap/extension-table-cell';
import TableHeader from '@tiptap/extension-table-header';
import TextAlign from '@tiptap/extension-text-align';
import {
  AlignCenter, AlignJustify, AlignLeft, AlignRight, Bold, Italic, Link2, Link2Off,
  List, ListOrdered, Table as TableIcon, Underline as UnderlineIcon,
} from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { cn } from '@/lib/utils';

export interface PolicyEditorProps {
  value: string;
  onChange: (html: string) => void;
  disabled?: boolean;
  invalid?: boolean;
  describedBy?: string;
}

const LINK_PATTERN = /^(https?:\/\/|mailto:|tel:|\/(?!\/))/i;

function ToolButton({
  label, active, disabled, onClick, children,
}: { label: string; active?: boolean; disabled?: boolean; onClick: () => void; children: React.ReactNode }) {
  return (
    <Button
      type="button"
      size="sm"
      variant={active ? 'secondary' : 'ghost'}
      className="h-8 w-8 p-0"
      title={label}
      aria-label={label}
      aria-pressed={!!active}
      disabled={disabled}
      onMouseDown={(e) => e.preventDefault()}
      onClick={onClick}
    >
      {children}
    </Button>
  );
}

/** Formatted-text editor for the managed public pages. */
export function PolicyBasicEditor({ value, onChange, disabled, invalid, describedBy }: PolicyEditorProps) {
  const [linkOpen, setLinkOpen] = useState(false);
  const [linkUrl, setLinkUrl] = useState('');
  const [linkError, setLinkError] = useState('');

  const editor = useEditor({
    extensions: [
      StarterKit.configure({ heading: { levels: [2, 3, 4] }, code: false, codeBlock: false }),
      Underline,
      Link.configure({ openOnClick: false, autolink: true, HTMLAttributes: { rel: 'noopener noreferrer', target: '_blank' } }),
      Table.configure({ resizable: false }),
      TableRow,
      TableHeader,
      TableCell,
      TextAlign.configure({ types: ['heading', 'paragraph'] }),
    ],
    content: value,
    editable: !disabled,
    editorProps: {
      attributes: {
        class: 'policy-content min-h-[320px] px-4 py-3 focus:outline-none',
        role: 'textbox',
        'aria-multiline': 'true',
        'aria-label': 'Content',
      },
    },
    onUpdate: ({ editor: e }) => onChange(e.isEmpty ? '' : e.getHTML()),
  });

  // Load content that arrives after the editor was created (or a reset).
  useEffect(() => {
    if (!editor) return;
    const current = editor.isEmpty ? '' : editor.getHTML();
    if (value !== current) editor.commands.setContent(value || '', false);
  }, [editor, value]);

  useEffect(() => {
    editor?.setEditable(!disabled);
  }, [editor, disabled]);

  if (!editor) return <div className="h-[380px] rounded-md border bg-muted/30" aria-busy="true" />;

  const headingValue = editor.isActive('heading', { level: 2 }) ? 'h2'
    : editor.isActive('heading', { level: 3 }) ? 'h3'
    : editor.isActive('heading', { level: 4 }) ? 'h4' : 'p';

  const setBlock = (v: string) => {
    const chain = editor.chain().focus();
    if (v === 'p') chain.setParagraph().run();
    else chain.setHeading({ level: Number(v.slice(1)) as 2 | 3 | 4 }).run();
  };

  const applyLink = () => {
    const url = linkUrl.trim();
    if (!LINK_PATTERN.test(url)) {
      setLinkError('Enter a link starting with https://, http://, mailto:, tel: or /');
      return;
    }
    editor.chain().focus().extendMarkRange('link').setLink({ href: url }).run();
    setLinkOpen(false);
  };

  const inTable = editor.isActive('table');

  return (
    <div
      className={cn('rounded-md border bg-background', invalid && 'border-destructive ring-1 ring-destructive', disabled && 'opacity-70')}
      aria-invalid={invalid || undefined}
      aria-describedby={describedBy}
    >
      <div className="flex flex-wrap items-center gap-1 border-b px-2 py-1.5" role="toolbar" aria-label="Formatting">
        <Select value={headingValue} onValueChange={setBlock} disabled={disabled}>
          <SelectTrigger className="h-8 w-[140px]" aria-label="Text style"><SelectValue /></SelectTrigger>
          <SelectContent>
            <SelectItem value="p">Paragraph</SelectItem>
            <SelectItem value="h2">Heading 1</SelectItem>
            <SelectItem value="h3">Heading 2</SelectItem>
            <SelectItem value="h4">Heading 3</SelectItem>
          </SelectContent>
        </Select>
        <span className="mx-1 h-5 w-px bg-border" />
        <ToolButton label="Bold" active={editor.isActive('bold')} disabled={disabled} onClick={() => editor.chain().focus().toggleBold().run()}><Bold className="h-4 w-4" /></ToolButton>
        <ToolButton label="Italic" active={editor.isActive('italic')} disabled={disabled} onClick={() => editor.chain().focus().toggleItalic().run()}><Italic className="h-4 w-4" /></ToolButton>
        <ToolButton label="Underline" active={editor.isActive('underline')} disabled={disabled} onClick={() => editor.chain().focus().toggleUnderline().run()}><UnderlineIcon className="h-4 w-4" /></ToolButton>
        <span className="mx-1 h-5 w-px bg-border" />
        <ToolButton label="Bullet points" active={editor.isActive('bulletList')} disabled={disabled} onClick={() => editor.chain().focus().toggleBulletList().run()}><List className="h-4 w-4" /></ToolButton>
        <ToolButton label="Numbered list" active={editor.isActive('orderedList')} disabled={disabled} onClick={() => editor.chain().focus().toggleOrderedList().run()}><ListOrdered className="h-4 w-4" /></ToolButton>
        <span className="mx-1 h-5 w-px bg-border" />
        <ToolButton label="Align left" active={editor.isActive({ textAlign: 'left' })} disabled={disabled} onClick={() => editor.chain().focus().setTextAlign('left').run()}><AlignLeft className="h-4 w-4" /></ToolButton>
        <ToolButton label="Align centre" active={editor.isActive({ textAlign: 'center' })} disabled={disabled} onClick={() => editor.chain().focus().setTextAlign('center').run()}><AlignCenter className="h-4 w-4" /></ToolButton>
        <ToolButton label="Align right" active={editor.isActive({ textAlign: 'right' })} disabled={disabled} onClick={() => editor.chain().focus().setTextAlign('right').run()}><AlignRight className="h-4 w-4" /></ToolButton>
        <ToolButton label="Justify" active={editor.isActive({ textAlign: 'justify' })} disabled={disabled} onClick={() => editor.chain().focus().setTextAlign('justify').run()}><AlignJustify className="h-4 w-4" /></ToolButton>
        <span className="mx-1 h-5 w-px bg-border" />
        <Popover
          open={linkOpen}
          onOpenChange={(open) => {
            setLinkOpen(open);
            if (open) {
              setLinkUrl(editor.getAttributes('link').href ?? '');
              setLinkError('');
            }
          }}
        >
          <PopoverTrigger asChild>
            <Button type="button" size="sm" variant={editor.isActive('link') ? 'secondary' : 'ghost'} className="h-8 w-8 p-0" title="Add link" aria-label="Add link" disabled={disabled}>
              <Link2 className="h-4 w-4" />
            </Button>
          </PopoverTrigger>
          <PopoverContent className="w-80 space-y-2" align="start">
            <label htmlFor="policy-link-url" className="text-sm font-medium">Link address</label>
            <Input
              id="policy-link-url"
              value={linkUrl}
              placeholder="https://"
              aria-invalid={!!linkError}
              onChange={(e) => { setLinkUrl(e.target.value); setLinkError(''); }}
              onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); applyLink(); } }}
            />
            {linkError && <p className="text-xs text-destructive">{linkError}</p>}
            <p className="text-xs text-muted-foreground">Select the text first, then apply the link.</p>
            <div className="flex justify-end">
              <Button type="button" size="sm" onClick={applyLink}>Apply link</Button>
            </div>
          </PopoverContent>
        </Popover>
        <ToolButton label="Remove link" disabled={disabled || !editor.isActive('link')} onClick={() => editor.chain().focus().unsetLink().run()}><Link2Off className="h-4 w-4" /></ToolButton>
        <span className="mx-1 h-5 w-px bg-border" />
        <ToolButton label="Insert table" disabled={disabled} onClick={() => editor.chain().focus().insertTable({ rows: 3, cols: 3, withHeaderRow: true }).run()}><TableIcon className="h-4 w-4" /></ToolButton>
        {inTable && (
          <div className="flex flex-wrap items-center gap-1">
            <Button type="button" size="sm" variant="outline" className="h-8" disabled={disabled} onClick={() => editor.chain().focus().addRowAfter().run()}>Add row</Button>
            <Button type="button" size="sm" variant="outline" className="h-8" disabled={disabled} onClick={() => editor.chain().focus().addColumnAfter().run()}>Add column</Button>
            <Button type="button" size="sm" variant="outline" className="h-8" disabled={disabled} onClick={() => editor.chain().focus().deleteRow().run()}>Delete row</Button>
            <Button type="button" size="sm" variant="outline" className="h-8" disabled={disabled} onClick={() => editor.chain().focus().deleteColumn().run()}>Delete column</Button>
            <Button type="button" size="sm" variant="outline" className="h-8" disabled={disabled} onClick={() => editor.chain().focus().deleteTable().run()}>Delete table</Button>
          </div>
        )}
      </div>
      <EditorContent editor={editor} />
    </div>
  );
}
