import * as React from "react";
import { CalendarDays } from "lucide-react";

import { cn } from "@/lib/utils";
import { numberPlusRefused } from "@/lib/numberSign";

const inputClasses = "flex h-10 w-full rounded-md border border-input bg-background px-3 py-2 text-base ring-offset-background file:border-0 file:bg-transparent file:text-sm file:font-medium file:text-foreground placeholder:text-muted-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 disabled:cursor-not-allowed disabled:opacity-50 md:text-sm";

const Input = React.forwardRef<HTMLInputElement, React.ComponentProps<"input">>(
  ({ className, type, ...props }, ref) => {
    const [nativeValue, setNativeValue] = React.useState(props.defaultValue ?? '');
    const numeric = type === 'number' || props.inputMode === 'numeric' || props.inputMode === 'decimal';
    if (type === 'date') {
      // Keep native date parsing, limits, keyboard support and calendar intact;
      // only its locale-dependent painted text is replaced by the ISO value.
      const value = props.value ?? nativeValue;
      const label = typeof value === 'string' ? value : '';
      return (
        <div className={cn(inputClasses, "relative items-center pr-10 focus-within:ring-2 focus-within:ring-ring focus-within:ring-offset-2", props.disabled && "cursor-not-allowed opacity-50", className)}>
          <span aria-hidden="true" className={cn("pointer-events-none truncate", !label && "text-muted-foreground")}>{label || 'yyyy-mm-dd'}</span>
          <CalendarDays aria-hidden="true" className="pointer-events-none absolute right-3 h-4 w-4 text-muted-foreground" />
          <input
            {...props}
            type="date"
            ref={ref}
            className="absolute inset-0 h-full w-full opacity-0 disabled:cursor-not-allowed"
            onChange={event => {
              setNativeValue(event.currentTarget.value);
              props.onChange?.(event);
            }}
            onClick={event => {
              props.onClick?.(event);
              if (event.defaultPrevented || props.disabled || props.readOnly) return;
              try { event.currentTarget.showPicker?.(); } catch { /* Native keyboard/calendar fallback. */ }
            }}
          />
        </div>
      );
    }
    return (
      <input
        type={type}
        className={cn(
          inputClasses,
          className,
        )}
        ref={ref}
        {...props}
        onKeyDown={event => {
          if (numeric && (event.key === '+' || event.key === 'Add')) event.preventDefault();
          if (!event.defaultPrevented) props.onKeyDown?.(event);
        }}
        onBeforeInput={event => {
          const data = (event.nativeEvent as InputEvent).data;
          if (numeric && numberPlusRefused(data)) event.preventDefault();
          if (!event.defaultPrevented) props.onBeforeInput?.(event);
        }}
        onPaste={event => {
          if (numeric && numberPlusRefused(event.clipboardData.getData('text'))) event.preventDefault();
          if (!event.defaultPrevented) props.onPaste?.(event);
        }}
        onDrop={event => {
          if (numeric && numberPlusRefused(event.dataTransfer.getData('text'))) event.preventDefault();
          if (!event.defaultPrevented) props.onDrop?.(event);
        }}
      />
    );
  },
);
Input.displayName = "Input";

export { Input };
