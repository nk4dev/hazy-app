import React, { useEffect, useRef, useState } from 'react';
import Quill from 'quill';

function postToFlutter(payload) {
  try {
    if (window.HazyNoteBridge && typeof window.HazyNoteBridge.postMessage === 'function') {
      window.HazyNoteBridge.postMessage(JSON.stringify(payload));
    }
  } catch (_) {
    // Running outside Flutter WebView.
  }
}

function countChars(text) {
  return text.replace(/\n$/, '').length;
}

export default function App() {
  const toolbarRef = useRef(null);
  const editorContainerRef = useRef(null);
  const quillRef = useRef(null);
  const titleRef = useRef('');
  const applyingInitRef = useRef(false);
  const emitTimerRef = useRef(null);

  const [title, setTitle] = useState('');
  const [titlePlaceholder, setTitlePlaceholder] = useState('タイトル');
  const [bodyPlaceholder, setBodyPlaceholder] = useState('ノートを入力…');
  const [theme, setTheme] = useState('light');
  const [charCount, setCharCount] = useState(0);
  const [dirty, setDirty] = useState(false);

  const emitSnapshot = (type = 'change') => {
    const quill = quillRef.current;
    if (!quill) return;
    const ops = quill.getContents().ops || [];
    const plainText = quill.getText().replace(/\n$/, '');
    postToFlutter({
      type,
      title: titleRef.current,
      ops,
      plainText,
    });
  };

  const scheduleEmit = () => {
    if (applyingInitRef.current) return;
    setDirty(true);
    if (emitTimerRef.current) clearTimeout(emitTimerRef.current);
    emitTimerRef.current = setTimeout(() => {
      emitSnapshot('change');
    }, 220);
  };

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
  }, [theme]);

  useEffect(() => {
    if (!editorContainerRef.current || !toolbarRef.current || quillRef.current) {
      return undefined;
    }

    const quill = new Quill(editorContainerRef.current, {
      theme: 'snow',
      placeholder: bodyPlaceholder,
      modules: {
        toolbar: toolbarRef.current,
      },
    });
    quillRef.current = quill;

    quill.on('text-change', () => {
      setCharCount(countChars(quill.getText()));
      scheduleEmit();
    });

    window.HazyNoteEditor = {
      init(payload) {
        if (!payload || typeof payload !== 'object') return;
        applyingInitRef.current = true;
        try {
          if (payload.theme === 'dark' || payload.theme === 'light') {
            setTheme(payload.theme);
          }
          if (typeof payload.titlePlaceholder === 'string') {
            setTitlePlaceholder(payload.titlePlaceholder);
          }
          if (typeof payload.bodyPlaceholder === 'string') {
            setBodyPlaceholder(payload.bodyPlaceholder);
            quill.root.dataset.placeholder = payload.bodyPlaceholder;
          }
          const nextTitle = typeof payload.title === 'string' ? payload.title : '';
          titleRef.current = nextTitle;
          setTitle(nextTitle);

          const ops = Array.isArray(payload.ops) ? payload.ops : [];
          if (ops.length > 0) {
            quill.setContents({ ops }, 'silent');
          } else {
            quill.setText('', 'silent');
          }
          setCharCount(countChars(quill.getText()));
          setDirty(false);
        } finally {
          applyingInitRef.current = false;
        }
      },
      setTheme(nextTheme) {
        if (nextTheme === 'dark' || nextTheme === 'light') {
          setTheme(nextTheme);
        }
      },
      requestSnapshot() {
        if (emitTimerRef.current) {
          clearTimeout(emitTimerRef.current);
          emitTimerRef.current = null;
        }
        setDirty(false);
        emitSnapshot('snapshot');
      },
      markSaved() {
        setDirty(false);
      },
    };

    postToFlutter({ type: 'ready' });

    return () => {
      if (emitTimerRef.current) clearTimeout(emitTimerRef.current);
      delete window.HazyNoteEditor;
    };
  }, []);

  const handleTitleChange = (e) => {
    const next = e.target.value;
    titleRef.current = next;
    setTitle(next);
    scheduleEmit();
  };

  return (
    <div className="hn-shell">
      <div className="hn-toolbar-wrap">
        <div ref={toolbarRef}>
          <span className="ql-formats">
            <button type="button" className="ql-header" value="1" aria-label="Heading 1" />
            <button type="button" className="ql-header" value="2" aria-label="Heading 2" />
          </span>
          <span className="ql-formats">
            <button type="button" className="ql-bold" aria-label="Bold" />
            <button type="button" className="ql-italic" aria-label="Italic" />
            <button type="button" className="ql-strike" aria-label="Strike" />
          </span>
          <span className="ql-formats">
            <button type="button" className="ql-list" value="bullet" aria-label="Bullet list" />
            <button type="button" className="ql-list" value="ordered" aria-label="Ordered list" />
            <button type="button" className="ql-list" value="check" aria-label="Checklist" />
          </span>
          <span className="ql-formats">
            <button type="button" className="ql-blockquote" aria-label="Quote" />
            <button type="button" className="ql-code-block" aria-label="Code block" />
            <button type="button" className="ql-link" aria-label="Link" />
          </span>
          <span className="ql-formats">
            <button type="button" className="ql-clean" aria-label="Clear formatting" />
          </span>
        </div>
      </div>

      <div className="hn-scroll">
        <div className="hn-doc">
          <input
            className="hn-title"
            type="text"
            value={title}
            onChange={handleTitleChange}
            placeholder={titlePlaceholder}
          />
          <div ref={editorContainerRef} />
        </div>
      </div>

      <div className="hn-footer">
        <span>
          <span className={`hn-dot ${dirty ? 'dirty' : 'saved'}`} />
          {dirty ? 'Local draft' : 'Ready'}
        </span>
        <span>{charCount} chars</span>
      </div>
    </div>
  );
}
